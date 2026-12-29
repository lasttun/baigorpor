import { onCall, onRequest, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { defineSecret } from "firebase-functions/params";
import * as admin from "firebase-admin";
import * as crypto from "node:crypto";
import Stripe from "stripe";

admin.initializeApp();
const db = admin.firestore();

const stripeSecretKey = defineSecret("STRIPE_SECRET_KEY");
const stripeWebhookSecret = defineSecret("STRIPE_WEBHOOK_SECRET");
const appleSharedSecret = defineSecret("APPLE_SHARED_SECRET");

const APPLE_BUNDLE_ID = "com.baigorpor.app";
const APPLE_PRODUCT_TO_PLAN: Record<string, PassPlanId> = {
  "com.baigorpor.app.sprint30": "sprint30",
  "com.baigorpor.app.season180": "season180",
  "com.baigorpor.app.annual365": "annual365",
};

// Official Apple Root CA fingerprints (SHA-256, normalized hex) to prevent forged self-signed x5c chains.
const TRUSTED_APPLE_ROOT_SHA256 = new Set([
  "63343ABFB89A6A03EBB57E9B3F5FA7BE7C4F5C756F3017B3A8C488C3653E9179", // Apple Root CA - G3
  "B0B1730ECBC7FF4505142C49F1295E6EDA6BCAED7E2C68C5BE91B5A11001F024", // Apple Root CA (G1)
]);

type PassPlanId = "sprint30" | "season180" | "annual365";

const PASS_DURATION_DAYS: Record<PassPlanId, number> = {
  sprint30: 30,
  season180: 180,
  annual365: 365,
};

const PLAN_PRICING_THB_SATANG: Record<
  PassPlanId,
  { amount: number; name: string; description: string }
> = {
  sprint30: {
    amount: 16900,
    name: "Baigorpor Sprint Pass 30 วัน",
    description: "ปลดล็อกคลังข้อสอบและ Full e-Exam 30 วัน (จ่ายครั้งเดียว ไม่ต่ออายุอัตโนมัติ)",
  },
  season180: {
    amount: 29900,
    name: "Baigorpor Season Pass 180 วัน",
    description: "ปลดล็อกครบ 180 วัน + วิเคราะห์จุดอ่อน Bayesian & SM-2",
  },
  annual365: {
    amount: 39900,
    name: "Baigorpor Annual Pass 365 วัน + รับประกันขยายฟรี",
    description: "ปลดล็อกเต็มรูปแบบ 365 วัน พร้อมสิทธิ์รับประกันสอบไม่ผ่านขยายฟรี 1 ปี",
  },
};

const ALLOWED_CHECKOUT_ORIGINS = new Set([
  "https://www.baigorpor.com",
  "https://baigorpor.com",
  "https://app.baigorpor.com",
  "https://book.baigorpor.com",
  "https://webbook.baigorpor.com",
  "https://baigorpor.web.app",
  "https://baigorpor.firebaseapp.com",
]);

function sanitizeReturnUrl(raw: unknown, fallback: string): string {
  if (typeof raw !== "string" || !raw.trim()) return fallback;
  try {
    const parsed = new URL(raw.trim());
    if (ALLOWED_CHECKOUT_ORIGINS.has(parsed.origin)) {
      return parsed.toString();
    }
    // Allow local dev servers strictly on loopback hostnames.
    if (
      (parsed.protocol === "http:" || parsed.protocol === "https:") &&
      (parsed.hostname === "localhost" || parsed.hostname === "127.0.0.1")
    ) {
      return parsed.toString();
    }
    return fallback;
  } catch {
    return fallback;
  }
}

const GUARANTEE_MIN_ATTEMPTS = 400;
const GUARANTEE_MIN_MOCKS = 2;

/**
 * Creates a server-authoritative Stripe Checkout Session (`mode: 'payment'`)
 * supporting PromptPay QR and Card in THB for authenticated non-guest accounts.
 */
export const createCheckoutSession = onCall(
  {
    region: "asia-southeast1",
    cors: true,
    secrets: [stripeSecretKey],
  },
  async (request) => {
    const uid = request.auth?.uid;
    const signInProvider = request.auth?.token?.firebase?.sign_in_provider;
    if (!uid || signInProvider === "anonymous") {
      throw new HttpsError(
        "failed-precondition",
        "กรุณาเข้าสู่ระบบหรือเชื่อมบัญชี (อีเมล, Apple หรือ Google) ก่อนชำระเงิน",
      );
    }

    const rawPlan = String(request.data?.plan ?? "").trim();
    if (rawPlan !== "sprint30" && rawPlan !== "season180" && rawPlan !== "annual365") {
      throw new HttpsError("invalid-argument", "ไม่พบแพ็กเกจที่เลือก");
    }
    const plan: PassPlanId = rawPlan;
    const spec = PLAN_PRICING_THB_SATANG[plan];

    const successUrl = sanitizeReturnUrl(
      request.data?.successUrl,
      "https://app.baigorpor.com/?payment=success",
    );
    const cancelUrl = sanitizeReturnUrl(
      request.data?.cancelUrl,
      "https://app.baigorpor.com/?payment=cancel",
    );

    const stripe = new Stripe(stripeSecretKey.value());
    const email = typeof request.auth?.token?.email === "string"
      ? request.auth.token.email
      : undefined;

    const session = await stripe.checkout.sessions.create({
      mode: "payment",
      // Rely on Dashboard Dynamic Payment Methods (PromptPay, Card, Apple Pay)
      locale: "th",
      line_items: [
        {
          quantity: 1,
          price_data: {
            currency: "thb",
            unit_amount: spec.amount,
            product_data: {
              name: spec.name,
              description: spec.description,
            },
          },
        },
      ],
      client_reference_id: uid,
      customer_email: email,
      metadata: {
        uid,
        plan,
      },
      payment_intent_data: {
        metadata: {
          uid,
          plan,
        },
      },
      success_url: successUrl,
      cancel_url: cancelUrl,
    });

    if (!session.url) {
      throw new HttpsError("internal", "Stripe ไม่ได้ส่งลิงก์ชำระเงินกลับมา");
    }

    return {
      ok: true,
      sessionId: session.id,
      url: session.url,
    };
  },
);

/**
 * Verifies signed Stripe One-Time Payment (`mode: 'payment'`) webhooks
 * (Card + PromptPay QR) and writes server-authoritative time-based access into
 * `users/{uid}/billing/entitlement`.
 */
export const stripeWebhook = onRequest(
  {
    region: "asia-southeast1",
    secrets: [stripeSecretKey, stripeWebhookSecret],
  },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    const sig = req.headers["stripe-signature"];
    if (typeof sig !== "string") {
      res.status(400).send("Missing stripe-signature");
      return;
    }

    const stripe = new Stripe(stripeSecretKey.value());
    let event: Stripe.Event;
    try {
      event = stripe.webhooks.constructEvent(
        req.rawBody,
        sig,
        stripeWebhookSecret.value(),
      );
    } catch (err) {
      res.status(400).send(`Webhook signature verification failed: ${String(err)}`);
      return;
    }

    if (
      event.type === "checkout.session.completed" ||
      event.type === "checkout.session.async_payment_succeeded"
    ) {
      const session = event.data.object as Stripe.Checkout.Session;
      if (session.payment_status !== "paid") {
        res.json({ received: true, skipped: "unpaid" });
        return;
      }
      const uid = session.metadata?.uid;
      const rawPlan = session.metadata?.plan;
      const plan: PassPlanId =
        rawPlan === "sprint30" || rawPlan === "season180" || rawPlan === "annual365"
          ? rawPlan
          : "season180";

      if (uid) {
        let source = session.payment_method_types?.includes("promptpay") &&
            session.payment_method_types.length === 1
          ? "stripe_promptpay"
          : "stripe_card";
        const paymentIntentId = typeof session.payment_intent === "string"
          ? session.payment_intent
          : session.payment_intent?.id;
        if (paymentIntentId) {
          try {
            const pi = await stripe.paymentIntents.retrieve(paymentIntentId, {
              expand: ["latest_charge"],
            });
            const latestCharge = pi.latest_charge;
            if (
              latestCharge &&
              typeof latestCharge !== "string" &&
              latestCharge.payment_method_details?.type === "promptpay"
            ) {
              source = "stripe_promptpay";
            }
          } catch {
            // Fall back safely to default source if charge inspection fails
          }
        }

        const now = new Date();
        const entRef = db.doc(`users/${uid}/billing/entitlement`);
        const processedRef = db.doc(`stripe_processed_sessions/${session.id}`);
        let didFulfill = false;
        await db.runTransaction(async (tx) => {
          const alreadyProcessed = await tx.get(processedRef);
          if (alreadyProcessed.exists) {
            return;
          }

          const existing = await tx.get(entRef);
          const curExpRaw = existing.data()?.expiresAt as string | undefined;
          const curExp = curExpRaw ? new Date(curExpRaw) : null;
          // Extend from remaining time if active, otherwise from now
          const base = curExp && curExp > now ? curExp : now;
          const expiresAt = new Date(base);
          expiresAt.setDate(expiresAt.getDate() + PASS_DURATION_DAYS[plan]);

          tx.set(processedRef, {
            uid,
            plan,
            source,
            paymentIntentId: paymentIntentId ?? null,
            amountTotal: session.amount_total ?? null,
            currency: session.currency ?? "thb",
            eventId: event.id,
            processedAt: now.toISOString(),
          });

          tx.set(entRef, {
            tier: plan,
            active: true,
            source,
            expiresAt: expiresAt.toISOString(),
            guaranteeEligible: plan === "annual365",
            guaranteeExtensionsUsed: existing.data()?.guaranteeExtensionsUsed ?? 0,
            maxDevices: 3,
            lastSessionId: session.id,
            updatedAt: now.toISOString(),
          });
          didFulfill = true;
        });

        if (didFulfill) {
          await db.collection("system_logs").add({
            channel: "STRIPE",
            event: "PAYMENT_SUCCESS",
            uid,
            plan,
            source,
            sessionId: session.id,
            amountTotal: session.amount_total ?? null,
            timestamp: admin.firestore.FieldValue.serverTimestamp(),
          });
        }
      }
    } else if (
      event.type === "charge.refunded" ||
      event.type === "charge.dispute.created"
    ) {
      let uid: string | undefined;
      let paymentIntentId: string | undefined;
      let shouldRevoke = false;

      if (event.type === "charge.refunded") {
        const charge = event.data.object as Stripe.Charge;
        uid = charge.metadata?.uid;
        paymentIntentId = typeof charge.payment_intent === "string"
          ? charge.payment_intent
          : charge.payment_intent?.id;
        shouldRevoke = Boolean(charge.refunded) || charge.amount_refunded >= charge.amount;
      } else {
        const dispute = event.data.object as Stripe.Dispute;
        paymentIntentId = typeof dispute.payment_intent === "string"
          ? dispute.payment_intent
          : dispute.payment_intent?.id;
        const chargeId = typeof dispute.charge === "string"
          ? dispute.charge
          : dispute.charge?.id;
        if (chargeId) {
          try {
            const charge = await stripe.charges.retrieve(chargeId);
            uid = charge.metadata?.uid;
          } catch {
            // Fall back to processed session lookup below
          }
        }
        shouldRevoke = true;
      }

      if (!uid && paymentIntentId) {
        const match = await db
          .collection("stripe_processed_sessions")
          .where("paymentIntentId", "==", paymentIntentId)
          .limit(1)
          .get();
        uid = match.docs[0]?.data()?.uid as string | undefined;
      }

      if (uid && shouldRevoke) {
        const now = new Date();
        const reasonSource = event.type === "charge.dispute.created" ? "disputed" : "refunded";
        const revocationRef = db.doc(`stripe_revocation_events/${event.id}`);
        const entRef = db.doc(`users/${uid}/billing/entitlement`);
        let didRevoke = false;

        await db.runTransaction(async (tx) => {
          const revSnap = await tx.get(revocationRef);
          if (revSnap.exists) return;

          const entSnap = await tx.get(entRef);
          tx.set(revocationRef, {
            uid,
            eventType: event.type,
            paymentIntentId: paymentIntentId ?? null,
            revokedAt: now.toISOString(),
          });
          tx.set(entRef, {
            tier: "free",
            active: false,
            source: reasonSource,
            expiresAt: now.toISOString(),
            guaranteeEligible: false,
            guaranteeExtensionsUsed: entSnap.data()?.guaranteeExtensionsUsed ?? 0,
            maxDevices: 3,
            updatedAt: now.toISOString(),
          });
          didRevoke = true;
        });

        if (didRevoke) {
          await db.collection("system_logs").add({
            channel: "STRIPE",
            event: event.type === "charge.dispute.created" ? "DISPUTE_CREATED" : "REFUND_PROCESSED",
            uid,
            paymentIntentId: paymentIntentId ?? null,
            timestamp: admin.firestore.FieldValue.serverTimestamp(),
          });
        }
      }
    }

    res.json({ received: true });
  },
);

/**
 * Verifies server-side Pass-or-Extend qualification (>= 400 attempts & >= 2 mocks)
 * and creates a pending claim for admin score-sheet verification.
 */
export const submitGuaranteeClaim = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "ต้องเข้าสู่ระบบก่อนยื่นขอขยายเวลา");
    }
    const entSnap = await db.doc(`users/${uid}/billing/entitlement`).get();
    const ent = entSnap.data();
    if (!ent || ent.tier !== "annual365" || !ent.guaranteeEligible) {
      throw new HttpsError("failed-precondition", "สิทธิ์รับประกันเฉพาะแพ็กเกจ Annual Pass 365 วัน");
    }
    if ((ent.guaranteeExtensionsUsed ?? 0) >= 1) {
      throw new HttpsError("already-exists", "คุณได้ใช้สิทธิ์ขยายเวลาฟรีครบ 1 ครั้งแล้ว");
    }

    const progressSnap = await db.collection(`users/${uid}/progress`).get();
    let totalAttempts = 0;
    let totalMocks = 0;
    for (const doc of progressSnap.docs) {
      const items = doc.data()?.items;
      if (Array.isArray(items)) {
        if (doc.id === "results") {
          totalMocks += items.length;
        } else if (doc.id.startsWith("attempts")) {
          totalAttempts += items.length;
        }
      }
    }

    if (totalAttempts < GUARANTEE_MIN_ATTEMPTS || totalMocks < GUARANTEE_MIN_MOCKS) {
      throw new HttpsError(
        "failed-precondition",
        `ต้องทำข้อสอบสะสมอย่างน้อย ${GUARANTEE_MIN_ATTEMPTS} ข้อ (ทำแล้ว ${totalAttempts}) และ Mock อย่างน้อย ${GUARANTEE_MIN_MOCKS} ชุด (ทำแล้ว ${totalMocks})`,
      );
    }

    const examSitting = String(request.data?.examSitting ?? "").trim().slice(0, 60);
    const proofNote = String(request.data?.proofNote ?? "").trim().slice(0, 300);
    const claimRef = db.collection(`users/${uid}/guarantee_claims`).doc();
    await claimRef.set({
      status: "pending_review",
      attemptsAtClaim: totalAttempts,
      mocksAtClaim: totalMocks,
      examSitting,
      proofNote,
      createdAt: new Date().toISOString(),
    });

    return { ok: true, claimId: claimRef.id };
  },
);

const MINIMUM_COHORT_SAMPLE = 20;

/**
 * Scheduled daily aggregator computing anonymous achievement rarity percentages
 * across active learners into `meta/achievement_rarity` (read-only for clients).
 */
export const computeCohortAchievementRarity = onSchedule(
  {
    region: "asia-southeast1",
    schedule: "every 24 hours",
  },
  async () => {
    const telemetrySnaps = await db
      .collectionGroup("progress")
      .where(admin.firestore.FieldPath.documentId(), "==", "telemetry")
      .get();

    const totalUsers = telemetrySnaps.size;
    if (totalUsers === 0) return;

    const badgeUnlockCounts: Record<string, number> = {};
    for (const doc of telemetrySnaps.docs) {
      const data = doc.data()?.data as Record<string, unknown> | undefined;
      const unlocked = data?.unlockedBadges;
      if (Array.isArray(unlocked)) {
        for (const id of unlocked) {
          if (typeof id === "string") {
            badgeUnlockCounts[id] = (badgeUnlockCounts[id] ?? 0) + 1;
          }
        }
      }
    }

    const percentages: Record<string, string> = {};
    if (totalUsers >= MINIMUM_COHORT_SAMPLE) {
      for (const [id, count] of Object.entries(badgeUnlockCounts)) {
        const pct = Math.max(0.1, (count / totalUsers) * 100);
        percentages[id] = `${pct.toFixed(1)}%`;
      }
    }

    await db.doc("meta/achievement_rarity").set({
      percentages,
      sampleSize: totalUsers,
      liveCohortActive: totalUsers >= MINIMUM_COHORT_SAMPLE,
      updatedAt: new Date().toISOString(),
    });
  },
);

async function assertAdmin(request: { auth?: { uid?: string; token?: Record<string, unknown> } }): Promise<string> {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "กรุณาเข้าสู่ระบบก่อนใช้งานส่วนผู้ดูแลระบบ");
  }
  if (request.auth?.token?.admin === true) {
    return uid;
  }
  const adminSnap = await db.doc(`admins/${uid}`).get();
  if (adminSnap.exists && adminSnap.data()?.active !== false) {
    return uid;
  }
  throw new HttpsError("permission-denied", "บัญชีนี้ไม่มีสิทธิ์ผู้ดูแลระบบ (Admin)");
}

const ALLOWED_REPORT_CATEGORIES = new Set([
  "question_error",
  "law_outdated",
  "app_bug",
  "payment_issue",
]);

const ALLOWED_REPORT_STATUSES = new Set([
  "open",
  "in_review",
  "resolved",
  "dismissed",
]);

/**
 * Allows learners (including Guest users) to submit question-error, outdated-law,
 * bug, or payment support reports into `error_reports/{reportId}`.
 */
export const submitErrorReport = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "กรุณาเข้าสู่ระบบก่อนส่งรายงานปัญหา");
    }

    const rawCat = String(request.data?.category ?? "question_error").trim();
    const category = ALLOWED_REPORT_CATEGORIES.has(rawCat) ? rawCat : "app_bug";
    const reason = String(request.data?.reason ?? "").trim().slice(0, 120);
    if (!reason) {
      throw new HttpsError("invalid-argument", "กรุณาระบุหัวข้อปัญหาที่พบ");
    }
    const detail = String(request.data?.detail ?? "").trim().slice(0, 1000);
    const itemId = String(request.data?.itemId ?? "").trim().slice(0, 64);
    const itemLabel = String(request.data?.itemLabel ?? "").trim().slice(0, 140);
    const screenContext = String(request.data?.screenContext ?? "").trim().slice(0, 120);
    const trackId = String(request.data?.trackId ?? "").trim().slice(0, 24);
    const email = typeof request.auth?.token?.email === "string"
      ? request.auth.token.email.slice(0, 160)
      : "";
    const displayName = typeof request.auth?.token?.name === "string"
      ? request.auth.token.name.slice(0, 80)
      : "";

    const nowIso = new Date().toISOString();
    const reportRef = db.collection("error_reports").doc();
    await reportRef.set({
      uid,
      userEmail: email,
      displayName,
      category,
      reason,
      detail,
      itemId: itemId || null,
      itemLabel: itemLabel || null,
      screenContext: screenContext || null,
      trackId: trackId || null,
      status: "open",
      adminNote: "",
      createdAt: nowIso,
      updatedAt: nowIso,
    });

    await db.collection("system_logs").add({
      channel: "SUPPORT",
      event: "ERROR_REPORT_CREATED",
      uid,
      reportId: reportRef.id,
      category,
      itemId: itemId || null,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });

    return { ok: true, reportId: reportRef.id };
  },
);

/**
 * Fetches Overview KPIs, Users + Entitlements, Error Reports,
 * Pending Pass-Guarantee Claims, and System Logs for the in-app Admin Console.
 */
export const adminGetDashboard = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    await assertAdmin(request);

    const [reportsSnap, claimsSnap, logsSnap, authList, adminsSnap, entitlementsSnap] = await Promise.all([
      db.collection("error_reports").orderBy("createdAt", "desc").limit(60).get(),
      db.collectionGroup("guarantee_claims").limit(80).get(),
      db.collection("system_logs").orderBy("timestamp", "desc").limit(80).get(),
      admin.auth().listUsers(200),
      db.collection("admins").get(),
      db.collectionGroup("billing").get(),
    ]);

    const adminMap = new Map<string, { active: boolean; role: string }>();
    for (const doc of adminsSnap.docs) {
      const d = doc.data();
      adminMap.set(doc.id, {
        active: d.active !== false,
        role: String(d.role ?? "admin"),
      });
    }

    const entMap = new Map<string, {
      tier: string;
      active: boolean;
      expiresAt: string | null;
      source: string | null;
    }>();
    for (const doc of entitlementsSnap.docs) {
      if (doc.id !== "entitlement") continue;
      const uid = doc.ref.parent.parent?.id;
      if (!uid) continue;
      const d = doc.data();
      entMap.set(uid, {
        tier: String(d.tier ?? "free"),
        active: d.active === true,
        expiresAt: d.expiresAt ? String(d.expiresAt) : null,
        source: d.source ? String(d.source) : null,
      });
    }

    const toIsoOrEmpty = (raw?: string): string => {
      if (!raw) return "";
      const ms = Date.parse(raw);
      return Number.isFinite(ms) ? new Date(ms).toISOString() : "";
    };

    const nowMs = Date.now();
    const users = authList.users
      .map((u) => {
        const ent = entMap.get(u.uid);
        const adm = adminMap.get(u.uid);
        const claimAdmin = u.customClaims?.admin === true;
        const isAdmin = claimAdmin || (adm?.active === true);
        const isAnonymous = !u.email && u.providerData.length === 0;
        const expiresAt = ent?.expiresAt ?? null;
        const notExpired = !expiresAt || new Date(expiresAt).getTime() > nowMs;
        const activePaid = Boolean(ent?.active && notExpired && ent.tier && ent.tier !== "free");
        return {
          uid: u.uid,
          email: u.email ?? "",
          displayName: u.displayName ?? "",
          isAnonymous,
          isAdmin,
          adminRole: claimAdmin && adm?.role ? adm.role : (isAdmin ? "admin" : ""),
          tier: ent?.tier ?? "free",
          entitlementActive: activePaid,
          expiresAt,
          source: ent?.source ?? null,
          createdAt: toIsoOrEmpty(u.metadata.creationTime),
          lastSignInAt: toIsoOrEmpty(u.metadata.lastSignInTime),
        };
      })
      .sort((a, b) => {
        if (a.isAdmin !== b.isAdmin) return a.isAdmin ? -1 : 1;
        if (a.entitlementActive !== b.entitlementActive) return a.entitlementActive ? -1 : 1;
        const aMs = a.lastSignInAt ? Date.parse(a.lastSignInAt) : 0;
        const bMs = b.lastSignInAt ? Date.parse(b.lastSignInAt) : 0;
        return bMs - aMs;
      });

    const reports = reportsSnap.docs.map((doc) => {
      const d = doc.data();
      return {
        id: doc.id,
        uid: String(d.uid ?? ""),
        userEmail: String(d.userEmail ?? ""),
        displayName: String(d.displayName ?? ""),
        category: String(d.category ?? "app_bug"),
        reason: String(d.reason ?? ""),
        detail: String(d.detail ?? ""),
        itemId: d.itemId ? String(d.itemId) : null,
        itemLabel: d.itemLabel ? String(d.itemLabel) : null,
        screenContext: d.screenContext ? String(d.screenContext) : null,
        status: String(d.status ?? "open"),
        adminNote: String(d.adminNote ?? ""),
        createdAt: String(d.createdAt ?? ""),
        updatedAt: String(d.updatedAt ?? ""),
      };
    });

    const claims = claimsSnap.docs
      .map((doc) => {
        const d = doc.data();
        const targetUid = doc.ref.parent.parent?.id ?? "";
        return {
          claimId: doc.id,
          targetUid,
          status: String(d.status ?? "pending_review"),
          attemptsAtClaim: Number(d.attemptsAtClaim ?? 0),
          mocksAtClaim: Number(d.mocksAtClaim ?? 0),
          examSitting: String(d.examSitting ?? ""),
          proofNote: String(d.proofNote ?? ""),
          adminNote: String(d.adminNote ?? ""),
          createdAt: String(d.createdAt ?? ""),
          reviewedAt: d.reviewedAt ? String(d.reviewedAt) : null,
        };
      })
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));

    let totalRevenueSatang = 0;
    let paymentEventCount = 0;
    const logs = logsSnap.docs.map((doc) => {
      const d = doc.data();
      const ts = d.timestamp as admin.firestore.Timestamp | undefined;
      const amountTotal = typeof d.amountTotal === "number" ? d.amountTotal : null;
      if (amountTotal && amountTotal > 0 && d.event !== "REFUND_PROCESSED") {
        totalRevenueSatang += amountTotal;
        paymentEventCount += 1;
      }
      return {
        id: doc.id,
        channel: String(d.channel ?? ""),
        event: String(d.event ?? ""),
        uid: d.uid ? String(d.uid) : null,
        plan: d.plan ? String(d.plan) : null,
        source: d.source ? String(d.source) : null,
        amountTotal,
        createdAt: ts ? ts.toDate().toISOString() : "",
      };
    });

    const stats = {
      totalUsers: users.length,
      registeredUsers: users.filter((u) => !u.isAnonymous).length,
      guestUsers: users.filter((u) => u.isAnonymous).length,
      paidUsers: users.filter((u) => u.entitlementActive).length,
      adminUsers: users.filter((u) => u.isAdmin).length,
      openReportsCount: reports.filter((r) => r.status !== "resolved" && r.status !== "dismissed").length,
      pendingClaimsCount: claims.filter((c) => c.status === "pending_review").length,
      totalRevenueThb: Math.round(totalRevenueSatang / 100),
      paymentEventCount,
    };

    return {
      ok: true,
      stats,
      users,
      reports,
      claims,
      logs,
    };
  },
);

/**
 * Fetches detailed exam history, recent attempts, prefs, SRS card stats,
 * Webbook chapter progress, and guarantee claims for a single user (`assertAdmin`).
 */
export const adminGetUserDetail = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    await assertAdmin(request);
    const targetUid = String(request.data?.targetUid ?? "").trim();
    if (!targetUid) {
      throw new HttpsError("invalid-argument", "กรุณาระบุ targetUid");
    }

    const toIsoOrEmpty = (raw?: string): string => {
      if (!raw) return "";
      const ms = Date.parse(raw);
      return Number.isFinite(ms) ? new Date(ms).toISOString() : "";
    };

    const [userRecord, entSnap, adminSnap, progressSnap, claimsSnap] = await Promise.all([
      admin.auth().getUser(targetUid),
      db.doc(`users/${targetUid}/billing/entitlement`).get(),
      db.doc(`admins/${targetUid}`).get(),
      db.collection(`users/${targetUid}/progress`).get(),
      db.collection(`users/${targetUid}/guarantee_claims`).get(),
    ]);

    const entData = entSnap.data();
    const nowMs = Date.now();
    const expiresAt = entData?.expiresAt ? String(entData.expiresAt) : null;
    const notExpired = !expiresAt || new Date(expiresAt).getTime() > nowMs;
    const entitlementActive = Boolean(entData?.active === true && notExpired && entData?.tier && entData.tier !== "free");
    const isAdmin = userRecord.customClaims?.admin === true || (adminSnap.exists && adminSnap.data()?.active !== false);

    const allAttempts: Array<{
      itemId: string;
      letter: string;
      correct: boolean;
      at: string;
      mode: string;
      confidence: string | null;
      seconds: number | null;
    }> = [];
    const results: Array<{
      id: string;
      title: string;
      correct: number;
      total: number;
      answered: number;
      byCategory: Record<string, [number, number]>;
      finishedAt: string;
      elapsedSeconds: number;
      slow: number | null;
      slowRight: number | null;
      lookups: number | null;
      lookedUp: number | null;
      limitSeconds: number | null;
    }> = [];
    let prefsData: Record<string, unknown> = {};
    let srsData: Record<string, unknown> = {};
    let telemetryData: Record<string, unknown> = {};

    for (const doc of progressSnap.docs) {
      const d = doc.data();
      if (doc.id === "results" && Array.isArray(d.items)) {
        for (const r of d.items) {
          if (typeof r !== "object" || r === null) continue;
          const catMap: Record<string, [number, number]> = {};
          if (typeof r.cat === "object" && r.cat !== null) {
            for (const [k, v] of Object.entries(r.cat as Record<string, unknown>)) {
              if (Array.isArray(v) && v.length >= 2) {
                catMap[k] = [Number(v[0] ?? 0), Number(v[1] ?? 0)];
              }
            }
          }
          results.push({
            id: String(r.id ?? ""),
            title: String(r.title ?? ""),
            correct: Number(r.c ?? 0),
            total: Number(r.n ?? 0),
            answered: Number(r.a ?? 0),
            byCategory: catMap,
            finishedAt: toIsoOrEmpty(String(r.t ?? "")),
            elapsedSeconds: Number(r.e ?? 0),
            slow: typeof r.slow === "number" ? r.slow : null,
            slowRight: typeof r.slowR === "number" ? r.slowR : null,
            lookups: typeof r.look === "number" ? r.look : null,
            lookedUp: typeof r.lookQ === "number" ? r.lookQ : null,
            limitSeconds: typeof r.lim === "number" ? r.lim : null,
          });
        }
      } else if (doc.id.startsWith("attempts") && Array.isArray(d.items)) {
        for (const a of d.items) {
          if (typeof a !== "object" || a === null) continue;
          allAttempts.push({
            itemId: String(a.i ?? ""),
            letter: String(a.l ?? ""),
            correct: a.c === true,
            at: toIsoOrEmpty(String(a.t ?? "")),
            mode: String(a.m ?? "drill"),
            confidence: typeof a.k === "string" ? a.k : null,
            seconds: typeof a.s === "number" ? a.s : null,
          });
        }
      } else if (doc.id === "prefs" && typeof d.data === "object" && d.data !== null) {
        prefsData = d.data as Record<string, unknown>;
      } else if (doc.id === "srs_cards" && typeof d.data === "object" && d.data !== null) {
        srsData = d.data as Record<string, unknown>;
      } else if (doc.id === "telemetry" && typeof d.data === "object" && d.data !== null) {
        telemetryData = d.data as Record<string, unknown>;
      }
    }

    allAttempts.sort((a, b) => {
      const am = a.at ? Date.parse(a.at) : 0;
      const bm = b.at ? Date.parse(b.at) : 0;
      return bm - am;
    });
    results.sort((a, b) => {
      const am = a.finishedAt ? Date.parse(a.finishedAt) : 0;
      const bm = b.finishedAt ? Date.parse(b.finishedAt) : 0;
      return bm - am;
    });

    let correctAttempts = 0;
    let drillAttempts = 0;
    let examAttempts = 0;
    let totalSeconds = 0;
    let timedCount = 0;
    let guessCount = 0;
    let unsureCount = 0;
    let sureCount = 0;
    let hypercorrectionCount = 0;
    let luckyGuessCount = 0;

    for (const a of allAttempts) {
      if (a.correct) correctAttempts++;
      if (a.mode === "exam") examAttempts++;
      else drillAttempts++;
      if (typeof a.seconds === "number" && a.seconds >= 0 && a.seconds < 3600) {
        totalSeconds += a.seconds;
        timedCount++;
      }
      if (a.confidence === "guess") {
        guessCount++;
        if (a.correct) luckyGuessCount++;
      } else if (a.confidence === "unsure") {
        unsureCount++;
      } else if (a.confidence === "sure") {
        sureCount++;
        if (!a.correct) hypercorrectionCount++;
      }
    }

    const srsKeys = Object.keys(srsData);
    let srsRecalled = 0;
    for (const k of srsKeys) {
      const st = srsData[k] as Record<string, unknown> | undefined;
      if (st && Number(st.r ?? 0) >= 1) srsRecalled++;
    }

    let webbookCompletedSlugs: string[] = [];
    const wbRaw = telemetryData.webbook_v1;
    if (typeof wbRaw === "string" && wbRaw.length > 0) {
      try {
        const wb = JSON.parse(wbRaw) as { completedSlugs?: Record<string, unknown> };
        if (wb.completedSlugs && typeof wb.completedSlugs === "object") {
          webbookCompletedSlugs = Object.entries(wb.completedSlugs)
            .filter(([, v]) => v === true)
            .map(([k]) => k);
        }
      } catch {
        // Ignore malformed optional snapshot
      }
    }

    const unlockedBadges = Array.isArray(telemetryData.unlockedBadges)
      ? telemetryData.unlockedBadges.length
      : 0;

    const eventCounts: Record<string, number> = {};
    if (typeof telemetryData.counts === "object" && telemetryData.counts !== null) {
      for (const [k, v] of Object.entries(telemetryData.counts as Record<string, unknown>)) {
        const n = Number(v ?? 0);
        if (Number.isFinite(n) && n > 0) eventCounts[k] = n;
      }
    }

    const recentEvents: Array<{ event: string; at: string; params?: Record<string, unknown> }> = [];
    if (Array.isArray(telemetryData.recent)) {
      for (const ev of telemetryData.recent) {
        if (typeof ev !== "object" || ev === null) continue;
        const e = ev as Record<string, unknown>;
        recentEvents.push({
          event: String(e.event ?? ""),
          at: toIsoOrEmpty(String(e.at ?? "")),
          ...(typeof e.params === "object" && e.params !== null
            ? { params: e.params as Record<string, unknown> }
            : {}),
        });
      }
      recentEvents.sort((a, b) => {
        const am = a.at ? Date.parse(a.at) : 0;
        const bm = b.at ? Date.parse(b.at) : 0;
        return bm - am;
      });
    }

    const errorTags: Record<string, number> = {};
    if (typeof prefsData.errorTags === "object" && prefsData.errorTags !== null) {
      for (const [k, v] of Object.entries(prefsData.errorTags as Record<string, unknown>)) {
        const n = Number(v ?? 0);
        if (Number.isFinite(n) && n > 0) errorTags[k] = n;
      }
    }

    const claims = claimsSnap.docs
      .map((doc) => {
        const d = doc.data();
        return {
          claimId: doc.id,
          targetUid,
          status: String(d.status ?? "pending_review"),
          attemptsAtClaim: Number(d.attemptsAtClaim ?? 0),
          mocksAtClaim: Number(d.mocksAtClaim ?? 0),
          examSitting: String(d.examSitting ?? ""),
          proofNote: String(d.proofNote ?? ""),
          adminNote: String(d.adminNote ?? ""),
          createdAt: toIsoOrEmpty(String(d.createdAt ?? "")),
          reviewedAt: d.reviewedAt ? toIsoOrEmpty(String(d.reviewedAt)) : null,
        };
      })
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));

    return {
      ok: true,
      profile: {
        uid: userRecord.uid,
        email: userRecord.email ?? "",
        displayName: userRecord.displayName ?? "",
        isAnonymous: !userRecord.email && userRecord.providerData.length === 0,
        isAdmin,
        tier: String(entData?.tier ?? "free"),
        entitlementActive,
        expiresAt,
        source: entData?.source ? String(entData.source) : null,
        createdAt: toIsoOrEmpty(userRecord.metadata.creationTime),
        lastSignInAt: toIsoOrEmpty(userRecord.metadata.lastSignInTime),
      },
      prefs: {
        track: String(prefsData.track ?? "bachelor"),
        role: String(prefsData.role ?? ""),
        targetDays: Number(prefsData.targetDays ?? 0),
        targetExamDate: prefsData.targetExamDate ? String(prefsData.targetExamDate) : null,
        dailyGoal: Number(prefsData.dailyGoal ?? 0),
        drillCount: Number(prefsData.drillCount ?? 0),
        srsReviews: Number(prefsData.srsReviews ?? 0),
        lawConsults: Number(prefsData.lawConsults ?? 0),
        bestStreak: Number(prefsData.bestStreak ?? 0),
        lastSrsDate: prefsData.lastSrsDate ? String(prefsData.lastSrsDate) : null,
      },
      summary: {
        totalAttempts: allAttempts.length,
        correctAttempts,
        drillAttempts,
        examAttempts,
        totalSeconds,
        timedCount,
        guessCount,
        unsureCount,
        sureCount,
        hypercorrectionCount,
        luckyGuessCount,
        unlockedBadges,
        srsCardsStarted: srsKeys.length,
        srsCardsRecalled: srsRecalled,
        webbookCompletedSlugs,
      },
      results: results.slice(0, 60),
      recentAttempts: allAttempts.slice(0, 100),
      allAttemptsCompact: allAttempts.slice(0, 2000).map((a) => ({
        i: a.itemId,
        c: a.correct,
        s: a.seconds,
      })),
      behavior: {
        firstSeenAt: toIsoOrEmpty(String(telemetryData.firstSeenAt ?? "")),
        lastEventAt: toIsoOrEmpty(String(telemetryData.lastEventAt ?? "")),
        eventCounts,
        recentEvents: recentEvents.slice(0, 30),
        errorTags,
      },
      claims,
    };
  },
);

const ALLOWED_ADMIN_TIERS = new Set(["free", "sprint30", "season180", "annual365"]);

/**
 * Grants, extends, or revokes a user's pass entitlement directly from the Admin Console.
 */
export const adminSetUserEntitlement = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    const adminUid = await assertAdmin(request);
    const targetUid = String(request.data?.targetUid ?? "").trim();
    const tier = String(request.data?.tier ?? "").trim();
    const rawDays = Number(request.data?.days ?? 0);
    const note = String(request.data?.note ?? "").trim().slice(0, 300);

    if (!targetUid) {
      throw new HttpsError("invalid-argument", "กรุณาระบุ targetUid");
    }
    if (!ALLOWED_ADMIN_TIERS.has(tier)) {
      throw new HttpsError("invalid-argument", "แพ็กเกจไม่ถูกต้อง");
    }

    const now = new Date();
    const nowIso = now.toISOString();
    const entRef = db.doc(`users/${targetUid}/billing/entitlement`);

    if (tier === "free") {
      await entRef.set({
        tier: "free",
        active: false,
        source: "admin_revoke",
        expiresAt: nowIso,
        guaranteeEligible: false,
        guaranteeExtensionsUsed: 0,
        maxDevices: 3,
        updatedAt: nowIso,
      });
    } else {
      const defaultDays = tier === "annual365" ? 365 : tier === "season180" ? 180 : 30;
      const days = Number.isFinite(rawDays) && rawDays > 0 && rawDays <= 3650 ? Math.round(rawDays) : defaultDays;
      const expiresAt = new Date(now);
      expiresAt.setDate(expiresAt.getDate() + days);

      await entRef.set({
        tier,
        active: true,
        source: "admin_grant",
        expiresAt: expiresAt.toISOString(),
        guaranteeEligible: false,
        guaranteeExtensionsUsed: 0,
        maxDevices: days >= 3000 ? 10 : 3,
        updatedAt: nowIso,
      });
    }

    await db.collection("system_logs").add({
      channel: "ADMIN",
      event: tier === "free" ? "ADMIN_ENTITLEMENT_REVOKED" : "ADMIN_ENTITLEMENT_GRANTED",
      uid: targetUid,
      plan: tier,
      source: note || adminUid,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });

    return { ok: true, targetUid, tier };
  },
);

/**
 * Grants or revokes Admin privileges (`admin: true` claim + `admins/{targetUid}` doc).
 * Blocks self-revocation so an owner cannot accidentally lock themselves out.
 */
export const adminSetAdminRole = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    const adminUid = await assertAdmin(request);
    const targetUid = String(request.data?.targetUid ?? "").trim();
    const isAdmin = request.data?.isAdmin === true;

    if (!targetUid) {
      throw new HttpsError("invalid-argument", "กรุณาระบุ targetUid");
    }
    if (!isAdmin && targetUid === adminUid) {
      throw new HttpsError("failed-precondition", "ไม่สามารถถอนสิทธิ์ผู้ดูแลของบัญชีตัวเองได้");
    }

    const userRecord = await admin.auth().getUser(targetUid);
    const existingClaims = userRecord.customClaims ?? {};
    await admin.auth().setCustomUserClaims(targetUid, {
      ...existingClaims,
      admin: isAdmin,
    });

    const nowIso = new Date().toISOString();
    await db.doc(`admins/${targetUid}`).set({
      active: isAdmin,
      email: userRecord.email ?? "",
      role: isAdmin ? "admin" : "revoked",
      updatedAt: nowIso,
      updatedBy: adminUid,
    }, { merge: true });

    await db.collection("system_logs").add({
      channel: "ADMIN",
      event: isAdmin ? "ADMIN_ROLE_GRANTED" : "ADMIN_ROLE_REVOKED",
      uid: targetUid,
      source: adminUid,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });

    return { ok: true, targetUid, isAdmin };
  },
);

interface VerifiedAppleTx {
  transactionId: string;
  productId: string;
  plan: PassPlanId;
  purchaseDateMs: number;
  environment: string;
  format: "storekit2_jws" | "storekit1_receipt";
}

function derBase64ToPem(b64: string): string {
  const clean = b64.replace(/\s+/g, "");
  const lines = clean.match(/.{1,64}/g) ?? [clean];
  return `-----BEGIN CERTIFICATE-----\n${lines.join("\n")}\n-----END CERTIFICATE-----\n`;
}

function verifyStoreKit2Jws(jws: string, expectedProductId?: string): VerifiedAppleTx {
  const parts = jws.split(".");
  if (parts.length !== 3) {
    throw new HttpsError("invalid-argument", "รูปแบบใบเสร็จ StoreKit 2 (JWS) ไม่ถูกต้อง");
  }
  const [headerB64, payloadB64, sigB64] = parts;
  let header: { alg?: string; x5c?: string[] };
  let payload: Record<string, unknown>;
  try {
    header = JSON.parse(Buffer.from(headerB64, "base64url").toString("utf8"));
    payload = JSON.parse(Buffer.from(payloadB64, "base64url").toString("utf8"));
  } catch {
    throw new HttpsError("invalid-argument", "ไม่สามารถถอดรหัสใบเสร็จ StoreKit 2 ได้");
  }

  if (header.alg !== "ES256" || !Array.isArray(header.x5c) || header.x5c.length < 3) {
    throw new HttpsError("permission-denied", "ไม่พบใบรับรอง Apple ในใบเสร็จ StoreKit 2");
  }

  const leaf = new crypto.X509Certificate(derBase64ToPem(header.x5c[0]));
  const intermediate = new crypto.X509Certificate(derBase64ToPem(header.x5c[1]));
  const root = new crypto.X509Certificate(derBase64ToPem(header.x5c[2]));

  // Verify pinned Apple Root CA fingerprint and certificate chain signatures.
  const rootFp = root.fingerprint256.replace(/:/g, "").toUpperCase();
  if (!TRUSTED_APPLE_ROOT_SHA256.has(rootFp)) {
    throw new HttpsError("permission-denied", "ใบรับรอง Root CA ไม่ใช่ของ Apple");
  }
  if (!intermediate.verify(root.publicKey) || !leaf.verify(intermediate.publicKey)) {
    throw new HttpsError("permission-denied", "ไม่สามารถยืนยันสายใบรับรองของ Apple ได้");
  }

  const sigValid = crypto.verify(
    "sha256",
    Buffer.from(`${headerB64}.${payloadB64}`, "utf8"),
    { key: leaf.publicKey, dsaEncoding: "ieee-p1363" },
    Buffer.from(sigB64, "base64url"),
  );
  if (!sigValid) {
    throw new HttpsError("permission-denied", "ลายเซ็นดิจิทัลของใบเสร็จ Apple ไม่ถูกต้อง");
  }

  const bundleId = String(payload.bundleId ?? "");
  if (bundleId !== APPLE_BUNDLE_ID) {
    throw new HttpsError("permission-denied", "ใบเสร็จนี้ไม่ตรงกับ Bundle ID ของแอป");
  }
  if (payload.revocationDate != null) {
    throw new HttpsError("failed-precondition", "รายการซื้อนี้ถูกยกเลิกหรือคืนเงินโดย Apple แล้ว");
  }

  const productId = String(payload.productId ?? "");
  const plan = APPLE_PRODUCT_TO_PLAN[productId];
  if (!plan || (expectedProductId && productId !== expectedProductId)) {
    throw new HttpsError("invalid-argument", "รหัสสินค้า Apple ไม่ตรงกับแพ็กเกจที่รองรับ");
  }

  const transactionId = String(payload.transactionId ?? "").trim();
  if (!transactionId) {
    throw new HttpsError("invalid-argument", "ไม่พบ transactionId ในใบเสร็จ StoreKit 2");
  }
  const purchaseDateMs = Number(payload.purchaseDate ?? Date.now());
  const environment = String(payload.environment ?? "Production");

  return {
    transactionId,
    productId,
    plan,
    purchaseDateMs: Number.isFinite(purchaseDateMs) ? purchaseDateMs : Date.now(),
    environment,
    format: "storekit2_jws",
  };
}

async function callAppleVerifyReceipt(url: string, body: Record<string, unknown>): Promise<Record<string, unknown>> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 12000);
  try {
    const res = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
      signal: controller.signal,
    });
    if (!res.ok) {
      throw new Error(`Apple verifyReceipt HTTP ${res.status}`);
    }
    return (await res.json()) as Record<string, unknown>;
  } finally {
    clearTimeout(timer);
  }
}

async function verifyLegacyAppleReceipt(
  base64Receipt: string,
  expectedProductId?: string,
  expectedTxId?: string,
): Promise<VerifiedAppleTx> {
  const cleanReceipt = base64Receipt.replace(/\s+/g, "");
  const payload = {
    "receipt-data": cleanReceipt,
    password: appleSharedSecret.value(),
    "exclude-old-transactions": true,
  };

  let environment = "Production";
  let appleRes = await callAppleVerifyReceipt("https://buy.itunes.apple.com/verifyReceipt", payload);
  if (appleRes.status === 21007) {
    environment = "Sandbox";
    appleRes = await callAppleVerifyReceipt("https://sandbox.itunes.apple.com/verifyReceipt", payload);
  }
  if (appleRes.status !== 0) {
    throw new HttpsError(
      "permission-denied",
      `Apple ปฏิเสธการตรวจสอบใบเสร็จ (status ${String(appleRes.status)})`,
    );
  }

  const receipt = (appleRes.receipt ?? {}) as Record<string, unknown>;
  if (String(receipt.bundle_id ?? "") !== APPLE_BUNDLE_ID) {
    throw new HttpsError("permission-denied", "ใบเสร็จนี้ไม่ตรงกับ Bundle ID ของแอป");
  }

  const latestList = Array.isArray(appleRes.latest_receipt_info) ? appleRes.latest_receipt_info : [];
  const inAppList = Array.isArray(receipt.in_app) ? receipt.in_app : [];
  const candidates = [...latestList, ...inAppList].filter(
    (item): item is Record<string, unknown> => typeof item === "object" && item !== null,
  );

  const matching = candidates
    .filter((tx) => {
      const pid = String(tx.product_id ?? "");
      if (!APPLE_PRODUCT_TO_PLAN[pid]) return false;
      if (expectedProductId && pid !== expectedProductId) return false;
      if (tx.cancellation_date_ms != null) return false;
      if (expectedTxId && String(tx.transaction_id ?? "") !== expectedTxId) return false;
      return true;
    })
    .sort((a, b) => Number(b.purchase_date_ms ?? 0) - Number(a.purchase_date_ms ?? 0));

  const picked = matching[0];
  if (!picked) {
    throw new HttpsError("not-found", "ไม่พบรายการสั่งซื้อที่ตรงกันในใบเสร็จ Apple");
  }

  const productId = String(picked.product_id);
  const transactionId = String(picked.transaction_id ?? "").trim();
  const purchaseDateMs = Number(picked.purchase_date_ms ?? Date.now());
  return {
    transactionId,
    productId,
    plan: APPLE_PRODUCT_TO_PLAN[productId],
    purchaseDateMs: Number.isFinite(purchaseDateMs) ? purchaseDateMs : Date.now(),
    environment,
    format: "storekit1_receipt",
  };
}

/**
 * Dual-format Apple App Store IAP receipt verifier supporting BOTH:
 * - StoreKit 2 signed JWS transactions (`eyJ...`) verified via pinned Apple Root CA + ES256
 * - StoreKit 1 legacy PKCS7 Base64 receipts verified via Apple `verifyReceipt` (+ 21007 Sandbox retry)
 */
export const verifyAppleReceipt = onCall(
  {
    region: "asia-southeast1",
    secrets: [appleSharedSecret],
  },
  async (request) => {
    const uid = request.auth?.uid;
    const signInProvider = request.auth?.token?.firebase?.sign_in_provider;
    if (!uid) {
      throw new HttpsError("unauthenticated", "กรุณาเข้าสู่ระบบก่อนยืนยันการสั่งซื้อ");
    }
    if (signInProvider === "anonymous") {
      throw new HttpsError(
        "failed-precondition",
        "กรุณาเชื่อมบัญชี (อีเมล, Apple หรือ Google) ก่อนยืนยันการสั่งซื้อ เพื่อป้องกันสิทธิ์สูญหาย",
      );
    }

    const serverVerificationData = String(request.data?.serverVerificationData ?? "").trim();
    const expectedProductId = typeof request.data?.productId === "string"
      ? request.data.productId.trim()
      : undefined;
    const expectedTxId = typeof request.data?.purchaseId === "string"
      ? request.data.purchaseId.trim()
      : undefined;
    const isRestore = request.data?.isRestore === true;

    if (!serverVerificationData) {
      throw new HttpsError("invalid-argument", "ไม่พบข้อมูลใบเสร็จจาก App Store");
    }

    const isJws = serverVerificationData.startsWith("eyJ") &&
      serverVerificationData.split(".").length === 3;

    const verified = isJws
      ? verifyStoreKit2Jws(serverVerificationData, expectedProductId)
      : await verifyLegacyAppleReceipt(serverVerificationData, expectedProductId, expectedTxId);

    const durationDays = PASS_DURATION_DAYS[verified.plan];
    const now = new Date();
    const nowIso = now.toISOString();
    const txRef = db.doc(`apple_processed_transactions/${verified.transactionId}`);
    const entRef = db.doc(`users/${uid}/billing/entitlement`);

    let finalExpiresAtIso = nowIso;
    let alreadyProcessed = false;

    await db.runTransaction(async (tx) => {
      const txSnap = await tx.get(txRef);
      const entSnap = await tx.get(entRef);

      if (txSnap.exists) {
        const ownerUid = String(txSnap.data()?.uid ?? "");
        if (ownerUid && ownerUid !== uid) {
          throw new HttpsError("already-exists", "ใบเสร็จนี้ถูกใช้งานกับบัญชีอื่นแล้ว");
        }
        alreadyProcessed = true;
        finalExpiresAtIso = String(entSnap.data()?.expiresAt ?? nowIso);
        if (!isRestore) return;
      }

      if (isRestore) {
        const purchasedExpires = new Date(verified.purchaseDateMs + durationDays * 24 * 60 * 60 * 1000);
        if (purchasedExpires <= now) {
          throw new HttpsError("failed-precondition", "สิทธิ์จากการสั่งซื้อรอบนี้หมดอายุแล้ว");
        }
        const curExpRaw = entSnap.data()?.expiresAt as string | undefined;
        const curExp = curExpRaw ? new Date(curExpRaw) : null;
        finalExpiresAtIso = (curExp && curExp > purchasedExpires ? curExp : purchasedExpires).toISOString();
      } else {
        const curExpRaw = entSnap.data()?.expiresAt as string | undefined;
        const curExp = curExpRaw ? new Date(curExpRaw) : null;
        const base = curExp && curExp > now ? curExp : now;
        const next = new Date(base);
        next.setDate(next.getDate() + durationDays);
        finalExpiresAtIso = next.toISOString();
      }

      if (!txSnap.exists) {
        tx.set(txRef, {
          uid,
          productId: verified.productId,
          plan: verified.plan,
          environment: verified.environment,
          format: verified.format,
          purchaseDateMs: verified.purchaseDateMs,
          processedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      tx.set(entRef, {
        tier: verified.plan,
        active: true,
        source: "apple_iap",
        expiresAt: finalExpiresAtIso,
        guaranteeEligible: verified.plan === "annual365",
        guaranteeExtensionsUsed: Number(entSnap.data()?.guaranteeExtensionsUsed ?? 0),
        maxDevices: 3,
        updatedAt: nowIso,
      });
    });

    if (!alreadyProcessed || isRestore) {
      await db.collection("system_logs").add({
        channel: "APPLE",
        event: isRestore ? "APPLE_IAP_RESTORED" : "APPLE_IAP_VERIFIED",
        uid,
        plan: verified.plan,
        source: `${verified.format}:${verified.environment}`,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    return {
      ok: true,
      alreadyProcessed,
      plan: verified.plan,
      expiresAt: finalExpiresAtIso,
      format: verified.format,
      environment: verified.environment,
    };
  },
);

/**
 * Updates status & admin note of an Error Report.
 */
export const adminResolveErrorReport = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    const adminUid = await assertAdmin(request);
    const reportId = String(request.data?.reportId ?? "").trim();
    const status = String(request.data?.status ?? "").trim();
    const adminNote = String(request.data?.adminNote ?? "").trim().slice(0, 500);

    if (!reportId) {
      throw new HttpsError("invalid-argument", "ไม่พบรหัสรายงานปัญหา");
    }
    if (!ALLOWED_REPORT_STATUSES.has(status)) {
      throw new HttpsError("invalid-argument", "สถานะรายงานไม่ถูกต้อง");
    }

    const reportRef = db.doc(`error_reports/${reportId}`);
    const snap = await reportRef.get();
    if (!snap.exists) {
      throw new HttpsError("not-found", "ไม่พบรายงานปัญหาที่ระบุ");
    }

    const nowIso = new Date().toISOString();
    await reportRef.update({
      status,
      adminNote,
      resolvedBy: adminUid,
      resolvedAt: status === "resolved" || status === "dismissed" ? nowIso : null,
      updatedAt: nowIso,
    });

    return { ok: true, status };
  },
);

/**
 * Approves or rejects a Pass-or-Extend Guarantee Claim atomically.
 * Approving grants +365 days on `users/{targetUid}/billing/entitlement`.
 */
export const adminReviewGuaranteeClaim = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    const adminUid = await assertAdmin(request);
    const targetUid = String(request.data?.targetUid ?? "").trim();
    const claimId = String(request.data?.claimId ?? "").trim();
    const decision = String(request.data?.decision ?? "").trim();
    const adminNote = String(request.data?.adminNote ?? "").trim().slice(0, 400);

    if (!targetUid || !claimId) {
      throw new HttpsError("invalid-argument", "กรุณาระบุ targetUid และ claimId");
    }
    if (decision !== "approved" && decision !== "rejected") {
      throw new HttpsError("invalid-argument", "decision ต้องเป็น approved หรือ rejected");
    }

    const claimRef = db.doc(`users/${targetUid}/guarantee_claims/${claimId}`);
    const entRef = db.doc(`users/${targetUid}/billing/entitlement`);
    const now = new Date();
    const nowIso = now.toISOString();

    let nextExpiresAtIso: string | null = null;
    await db.runTransaction(async (tx) => {
      const claimSnap = await tx.get(claimRef);
      if (!claimSnap.exists) {
        throw new HttpsError("not-found", "ไม่พบคำขอรับประกันที่ระบุ");
      }
      if (claimSnap.data()?.status !== "pending_review") {
        throw new HttpsError("failed-precondition", "คำขอนี้ถูกพิจารณาไปแล้ว");
      }

      tx.update(claimRef, {
        status: decision,
        adminNote,
        reviewedBy: adminUid,
        reviewedAt: nowIso,
      });

      if (decision === "approved") {
        const entSnap = await tx.get(entRef);
        const curExpRaw = entSnap.data()?.expiresAt as string | undefined;
        const curExp = curExpRaw ? new Date(curExpRaw) : null;
        const base = curExp && curExp > now ? curExp : now;
        const extended = new Date(base);
        extended.setDate(extended.getDate() + 365);
        nextExpiresAtIso = extended.toISOString();

        const used = Number(entSnap.data()?.guaranteeExtensionsUsed ?? 0) + 1;
        tx.set(entRef, {
          tier: "annual365",
          active: true,
          source: "guarantee_extension",
          expiresAt: nextExpiresAtIso,
          guaranteeEligible: false,
          guaranteeExtensionsUsed: used,
          maxDevices: 3,
          updatedAt: nowIso,
        });
      }
    });

    await db.collection("system_logs").add({
      channel: "GUARANTEE",
      event: decision === "approved" ? "GUARANTEE_APPROVED" : "GUARANTEE_REJECTED",
      uid: targetUid,
      claimId,
      reviewedBy: adminUid,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });

    return { ok: true, decision, expiresAt: nextExpiresAtIso };
  },
);
