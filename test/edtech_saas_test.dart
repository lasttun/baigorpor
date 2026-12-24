import 'dart:convert';
import 'dart:io';

import 'package:baigorpor/state/achievements.dart';
import 'package:baigorpor/state/analytics_service.dart';
import 'package:baigorpor/state/app_state.dart';
import 'package:baigorpor/state/edtech_metrics.dart';
import 'package:baigorpor/state/entitlement.dart';
import 'package:baigorpor/state/ocsc_archetypes.dart';
import 'package:baigorpor/state/sound_service.dart';
import 'package:baigorpor/state/user_account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepkit/prepkit.dart';

Map<String, dynamic> _readContent(String name) =>
    jsonDecode(File('assets/content/$name').readAsStringSync()) as Map<String, dynamic>;

Attempt _att(
  String id, {
  String? itemId,
  required bool correct,
  Confidence? confidence,
  int? seconds,
}) =>
    Attempt(
      id: id,
      itemId: itemId ?? 'q_$id',
      letter: 'ก',
      correct: correct,
      at: DateTime.utc(2026, 11, 28, 12),
      mode: 'drill',
      confidence: confidence,
      seconds: seconds,
    );

void main() {
  group('CalibrationReport', () {
    test('returns insufficientData when fewer than 5 rated attempts exist', () {
      final report = CalibrationReport.analyze([
        _att('1', correct: true, confidence: Confidence.sure),
        _att('2', correct: false, confidence: Confidence.guess),
      ]);
      expect(report.totalRated, 2);
      expect(report.tendency, CalibrationTendency.insufficientData);
    });

    test('detects overconfident pattern with elevated Brier score', () {
      final report = CalibrationReport.analyze([
        for (var i = 0; i < 6; i++) _att('o$i', correct: false, confidence: Confidence.sure),
      ]);
      expect(report.tendency, CalibrationTendency.overconfident);
      expect(report.brierScore!, greaterThan(0.7));
    });

    test('detects well-calibrated learner', () {
      final report = CalibrationReport.analyze([
        for (var i = 0; i < 9; i++) _att('s$i', correct: true, confidence: Confidence.sure),
        _att('s9', correct: false, confidence: Confidence.sure),
        _att('g0', correct: false, confidence: Confidence.guess),
        _att('g1', correct: false, confidence: Confidence.guess),
        _att('g2', correct: true, confidence: Confidence.guess),
      ]);
      expect(report.tendency, CalibrationTendency.wellCalibrated);
      expect(report.brierScore!, lessThan(0.15));
    });
  });

  group('FluencyReport', () {
    test('tracks time traps (>90s) and slow-correct item IDs', () {
      final report = FluencyReport.analyze([
        _att('1', itemId: 'fast_ok', correct: true, seconds: 40),
        _att('2', itemId: 'slow_ok', correct: true, seconds: 120),
        _att('3', itemId: 'slow_bad', correct: false, seconds: 150),
      ]);
      expect(report.timedCount, 3);
      expect(report.timeTrapCount, 2);
      expect(report.slowCorrectItemIds, ['slow_ok']);
      expect(report.averageSeconds, 103);
    });
  });

  group('FunnelTelemetry & ExamPassEntitlement', () {
    test('FunnelTelemetry merges max counts and bounds recent history', () {
      final t1 = FunnelTelemetry();
      for (var i = 0; i < 35; i++) {
        t1.record('drill_answered', at: DateTime.utc(2026, 11, 28, 10, i));
      }
      expect(t1.recentEvents.length, FunnelTelemetry.maxRecentEvents);
      expect(t1.countOf('drill_answered'), 35);

      final t2 = FunnelTelemetry();
      t2.record('paywall_viewed', at: DateTime.utc(2026, 11, 28, 11));
      t2.record('drill_answered', at: DateTime.utc(2026, 11, 28, 11));

      final merged = FunnelTelemetry.fromJson(
        FunnelTelemetry.mergeMaps(t1.toJson(), t2.toJson()),
      );
      expect(merged.countOf('drill_answered'), 35);
      expect(merged.countOf('paywall_viewed'), 1);
    });

    test('ExamPassEntitlement validates active status, legacy tiers, and guarantee qualification', () {
      final future = DateTime.utc(2027, 1, 1);
      final past = DateTime.utc(2025, 1, 1);
      final activePass = ExamPassEntitlement(
        tier: ExamPassTier.annual365,
        active: true,
        expiresAt: future,
        source: 'stripe_promptpay',
        guaranteeEligible: true,
      );
      final expiredPass = ExamPassEntitlement(
        tier: ExamPassTier.season180,
        active: true,
        expiresAt: past,
        source: 'apple_iap',
      );
      final legacyMigrated = ExamPassEntitlement.fromJson({
        'tier': 'examPass',
        'active': true,
        'expiresAt': future.toIso8601String(),
      });
      final now = DateTime.utc(2026, 11, 28);
      expect(activePass.isUnlockedAt(now), isTrue);
      expect(expiredPass.isUnlockedAt(now), isFalse);
      expect(legacyMigrated.tier, ExamPassTier.annual365);
      expect(legacyMigrated.guaranteeEligible, isTrue);
      expect(const ExamPassEntitlement().isUnlockedAt(now), isFalse);

      expect(activePass.guaranteeStatus(attemptsDone: 100, mocksDone: 1).isQualified, isFalse);
      expect(activePass.guaranteeStatus(attemptsDone: 400, mocksDone: 2).isQualified, isTrue);

      final guest = UserAccount(
        id: 'g1',
        displayName: 'Guest',
        email: '',
        provider: AuthProviderType.guest,
        createdAt: now,
      );
      final registered = UserAccount(
        id: 'u1',
        displayName: 'User',
        email: 'u@test.com',
        provider: AuthProviderType.email,
        createdAt: now,
      );
      expect(ExamPassEntitlement.canPurchasePass(guest), isFalse);
      expect(ExamPassEntitlement.canPurchasePass(registered), isTrue);
    });
  });

  group('Dynamic Cohort Rarity & AppState integration', () {
    late ContentBundle bundle;

    setUpAll(() {
      bundle = ContentBundle.fromJson(
        bank: _readContent('bank.json'),
        blocks: _readContent('blocks.json'),
        exhibits: _readContent('exhibits.json'),
        taxonomy: _readContent('taxonomy.json'),
        references: _readContent('references.json'),
        alerts: _readContent('alerts.json'),
      );
    });

    test('applies cohortRarity overrides and starts fluency drill for slow-correct items', () {
      final slowItem = bundle.active.first;
      final state = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: [
          _att('s1', itemId: slowItem.id, correct: true, seconds: 115),
        ],
        cards: const {},
        results: const [],
        cohortRarity: const {'meta_baseline': '64.2%'},
      );

      final baseline = state.achievements.firstWhere((a) => a.badge.id == 'meta_baseline');
      expect(baseline.badge.rarity, '64.2%');
      expect(state.telemetry.countOf('app_opened'), 1);

      state.recordPaywallViewed();
      expect(state.telemetry.countOf('paywall_viewed'), 1);

      state.startFluencyDrill();
      expect(state.activeSession?.items.first.id, slowItem.id);
      expect(state.telemetry.countOf('fluency_drill_started'), 1);
    });

    test('exam-aligned badge rules enforce genuine mastery, fluency streak, and live sample threshold', () {
      final a1 = bundle.active.firstWhere((i) => i.category == 'A1');
      final a2 = bundle.active.firstWhere((i) => i.category == 'A2');
      final a3 = bundle.active.firstWhere((i) => i.category == 'A3');

      // 1) Just 1 correct answer per category must NOT unlock mast_gate (requires minAnswered: 10)
      final shallowState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: [
          _att('g1', itemId: a1.id, correct: true), // untimed!
          _att('g2', itemId: a2.id, correct: true),
          _att('g3', itemId: a3.id, correct: true),
        ],
        cards: const {},
        results: const [],
        srsReviewCount: 5, // flipped cards without reps >= 1
        cohortRarity: const {'_sampleSize': '25', 'pace_platinum': '2.1%'},
      );

      final gateBadge = shallowState.achievements.firstWhere((a) => a.badge.id == 'mast_gate');
      expect(gateBadge.unlocked, isFalse);
      expect(shallowState.masteryRank, 1);

      // Passing Mini Mock 30 unlocks Rank 4; passing Full Mock 100 unlocks Rank 5 (aligned with ProgressTab)
      final mock30Pass = ExamResult(
        id: 'm30',
        title: 'Mini Mock 30',
        correct: 24,
        total: 30,
        answered: 30,
        byCategory: const {'A1': (12, 15), 'A2': (6, 8), 'A3': (6, 7)},
        finishedAt: DateTime.utc(2026, 11, 28),
        elapsed: const Duration(minutes: 25),
      );
      final miniState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: [_att('m1', itemId: a1.id, correct: true)],
        cards: const {},
        results: [mock30Pass],
      );
      expect(miniState.masteryRank, 4);

      final full100State = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: [_att('m1', itemId: a1.id, correct: true)],
        cards: const {},
        results: [
          ExamResult(
            id: 'm100',
            title: 'Full Mock 100',
            correct: 80,
            total: 100,
            answered: 100,
            byCategory: const {'A1': (40, 50), 'A2': (20, 25), 'A3': (20, 25)},
            finishedAt: DateTime.utc(2026, 11, 28),
            elapsed: const Duration(minutes: 140),
          ),
        ],
      );
      expect(full100State.masteryRank, 5);

      // 2) Untimed attempts (seconds == null) must NOT award pace_fluency
      final fluencyBadge = shallowState.achievements.firstWhere((a) => a.badge.id == 'pace_fluency');
      expect(fluencyBadge.current, 0);

      // 3) Blind srsReviews without recalled CardState (reps >= 1) does NOT unlock srs_spacing
      final spacingBadge = shallowState.achievements.firstWhere((a) => a.badge.id == 'srs_spacing');
      expect(spacingBadge.current, 0);
      expect(spacingBadge.unlocked, isFalse);

      // 4) Live cohort sample size >= 20 activates live cohort flag & Ultra Rare tier
      expect(shallowState.hasLiveCohortRarity, isTrue);
      expect(shallowState.cohortSampleSize, 25);
      final plat = shallowState.achievements.firstWhere((a) => a.badge.id == 'pace_platinum');
      expect(plat.badge.rarity, '2.1%');
      expect(plat.badge.rarityTier, AchievementRarityTier.ultraRare);
      expect(plat.badge.isRare, isTrue);

      // 5) 10 consecutive timed <=90s correct attempts DO unlock pace_fluency & fix a missed item boosts mast_remediate
      final streakState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: [
          _att('miss0', itemId: a1.id, correct: false, seconds: 40),
          for (var i = 0; i < 10; i++)
            _att('ok$i', itemId: i == 0 ? a1.id : a2.id, correct: true, seconds: 35),
        ],
        cards: const {},
        results: const [],
      );
      expect(streakState.achievements.firstWhere((a) => a.badge.id == 'pace_fluency').unlocked, isTrue);
      expect(streakState.achievements.firstWhere((a) => a.badge.id == 'mast_remediate').current, greaterThanOrEqualTo(1));
    });

    test('dailyFlameStreak & dailyFuel track consecutive study days and daily goal progress', () {
      final a1 = bundle.active.first;
      final ref = DateTime(2026, 11, 28, 18, 0);
      final flameState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        dailyGoalCount: 5,
        attempts: [
          Attempt(itemId: a1.id, letter: 'ก', correct: true, at: DateTime(2026, 11, 26, 9), mode: 'drill'),
          Attempt(itemId: a1.id, letter: 'ก', correct: true, at: DateTime(2026, 11, 27, 20), mode: 'drill'),
          Attempt(itemId: a1.id, letter: 'ก', correct: true, at: DateTime(2026, 11, 28, 10), mode: 'drill'),
          Attempt(itemId: a1.id, letter: 'ก', correct: true, at: DateTime(2026, 11, 28, 11), mode: 'drill'),
        ],
        cards: const {},
        results: const [],
      );
      expect(flameState.todayAttemptCount(ref), 2);
      expect(flameState.dailyFlameStreak(ref), 3);
      expect(flameState.hasStartedFlameToday(ref), isTrue);
      expect(flameState.hasCompletedDailyGoal(ref), isFalse);
      expect(flameState.dailyFuel(ref).statusHeadline, contains('2/5 ข้อ'));

      final afterGap = DateTime(2026, 11, 30, 12, 0);
      expect(flameState.dailyFlameStreak(afterGap), 0);
    });

    test('setUseLoopedFont toggles ChulabhornLikitText vs LINESeedSansTH and persists across reload', () async {
      final store = MemoryProgressStore();
      final state = await AppState.load(bundle, store);
      expect(state.useLoopedFont, isFalse);
      expect(state.activeFontFamily, 'LINESeedSansTH');

      state.setUseLoopedFont(true);
      await Future<void>.delayed(Duration.zero);
      expect(state.useLoopedFont, isTrue);
      expect(state.activeFontFamily, 'ChulabhornLikitText');

      final reloaded = await AppState.load(bundle, store);
      expect(reloaded.useLoopedFont, isTrue);
      expect(reloaded.activeFontFamily, 'ChulabhornLikitText');
    });

    test('Free tier enforces daily drill (20) & mock (1) quotas and unlocks with ExamPassEntitlement', () {
      final a1 = bundle.active.first;
      final now = DateTime.now();

      // 17 today drill attempts + 1 exam attempt should leave exactly 3 free drill questions today
      final partialFree = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        allowBetaUnlock: false,
        drillCountLimit: 15,
        attempts: [
          for (var i = 0; i < 17; i++)
            Attempt(id: 'd$i', itemId: a1.id, letter: 'ก', correct: true, at: now, mode: 'drill'),
          Attempt(id: 'e0', itemId: a1.id, letter: 'ก', correct: true, at: now, mode: 'exam'),
        ],
        cards: const {},
        results: const [],
      );
      expect(partialFree.hasExamPass, isFalse);
      expect(partialFree.todayDrillAttemptCount(now), 17);
      expect(partialFree.remainingFreeDrillCount(now), 3);
      expect(partialFree.startConfiguredDrill(), isTrue);
      expect(partialFree.activeSession!.items.length, 3);
      expect(partialFree.startMockExam(count: 100), isFalse);
      expect(partialFree.startMockExam(count: 30), isTrue);

      // At 20/20 drill attempts and 1/1 mock completed, both drill and mock are gated
      final cappedFree = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        allowBetaUnlock: false,
        attempts: [
          for (var i = 0; i < 20; i++)
            Attempt(id: 'd$i', itemId: a1.id, letter: 'ก', correct: true, at: now, mode: 'drill'),
        ],
        cards: const {},
        results: [
          ExamResult(
            id: 'mock:30:1',
            title: 'Mini Mock',
            correct: 20,
            total: 30,
            answered: 30,
            byCategory: const {'A1': (10, 15), 'A2': (5, 8), 'A3': (5, 7)},
            finishedAt: now,
            elapsed: const Duration(minutes: 25),
          ),
        ],
      );
      expect(cappedFree.isDailyDrillQuotaExceeded(now), isTrue);
      expect(cappedFree.isMockQuotaExceeded, isTrue);
      expect(cappedFree.startConfiguredDrill(), isFalse);
      expect(cappedFree.startMistakeReview(), isFalse);
      expect(cappedFree.startMockExam(count: 30), isFalse);

      // Active paid Pass lifts all quotas cleanly
      final paidState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        allowBetaUnlock: false,
        attempts: cappedFree.attempts,
        cards: const {},
        results: cappedFree.results,
        entitlement: ExamPassEntitlement(
          tier: ExamPassTier.season180,
          active: true,
          expiresAt: now.add(const Duration(days: 90)),
        ),
      );
      expect(paidState.hasExamPass, isTrue);
      expect(paidState.isDailyDrillQuotaExceeded(now), isFalse);
      expect(paidState.startConfiguredDrill(), isTrue);
      expect(paidState.startMockExam(count: 100), isTrue);
    });

    test('OcscArchetype, SoundService prefs persistence, and grade labels work cleanly', () async {
      final store = MemoryProgressStore();
      final emptyState = await AppState.load(bundle, store);
      expect(OcscArchetype.resolve(emptyState).id, 'newcomer');
      expect(OcscArchetype.gradeLabel(0.82), 'RANK SSS');
      expect(OcscArchetype.gradeLabel(0.72), 'RANK A');
      expect(OcscArchetype.gradeLabel(0.60), 'RANK B');
      expect(OcscArchetype.gradeLabel(0.45), 'RANK C');

      expect(emptyState.soundEnabled, isTrue);
      emptyState.setSoundEnabled(false);
      await Future<void>.delayed(Duration.zero);
      expect(SoundService.instance.enabled, isFalse);

      final reloaded = await AppState.load(bundle, store);
      expect(reloaded.soundEnabled, isFalse);
      expect(SoundService.instance.enabled, isFalse);

      // Re-enable cleanly so subsequent tests keep default soundEnabled=true behavior
      reloaded.setSoundEnabled(true);
      await SoundService.instance.playCorrect();
    });

    test('AppState billing actions enforce auth/guarantee guards and call BillingService', () async {
      final fakeBilling = _FakeBillingService();
      final guestState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: const [],
        cards: const {},
        results: const [],
        billing: fakeBilling,
      );

      expect(
        () => guestState.startWebCheckout(ExamPassTier.season180),
        throwsA(isA<BillingException>()),
      );

      final a1 = bundle.active.first;
      final eligibleState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: [
          for (var i = 0; i < 400; i++) _att('g$i', itemId: a1.id, correct: true),
        ],
        cards: const {},
        results: [
          for (var m = 0; m < 2; m++)
            ExamResult(
              id: 'm$m',
              title: 'Mock $m',
              correct: 25,
              total: 30,
              answered: 30,
              byCategory: const {'A1': (12, 15), 'A2': (6, 8), 'A3': (7, 7)},
              finishedAt: DateTime.utc(2026, 11, 28, m + 1),
              elapsed: const Duration(minutes: 20),
            ),
        ],
        account: UserAccount(
          id: 'uid_paid',
          displayName: 'Paid Learner',
          email: 'paid@baigorpor.th',
          provider: AuthProviderType.email,
          createdAt: DateTime.utc(2026, 1, 1),
        ),
        entitlement: ExamPassEntitlement(
          tier: ExamPassTier.annual365,
          active: true,
          guaranteeEligible: true,
          expiresAt: DateTime.utc(2027, 11, 28),
        ),
        billing: fakeBilling,
      );

      final url = await eligibleState.startWebCheckout(
        ExamPassTier.annual365,
        returnBaseUri: Uri.parse('https://baigorpor.web.app/'),
      );
      expect(url.toString(), contains('checkout.stripe.com'));
      expect(fakeBilling.lastTier, ExamPassTier.annual365);

      final claimId = await eligibleState.submitGuaranteeClaim(
        examSitting: 'ภาค ก. 2569',
        proofNote: 'Ref #1234',
      );
      expect(claimId, 'claim_test_001');
      expect(eligibleState.telemetry.countOf('checkout_started'), 1);
      expect(eligibleState.telemetry.countOf('guarantee_claim_submitted'), 1);
    });

    test('Error Reporting & Admin Inbox operations validate inputs, track telemetry, and call Admin backend', () async {
      final fakeBilling = _FakeBillingService(isAdminResult: true);
      final userState = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: const [],
        cards: const {},
        results: const [],
        account: UserAccount(
          id: 'uid_admin_01',
          displayName: 'Admin User',
          email: 'admin@baigorpor.com',
          provider: AuthProviderType.email,
          createdAt: DateTime.utc(2026, 1, 1),
        ),
        isAdmin: true,
        billing: fakeBilling,
      );

      expect(
        () => userState.submitErrorReport(
          category: ErrorReportCategory.questionError,
          reason: '   ',
        ),
        throwsA(isA<BillingException>()),
      );

      final reportId = await userState.submitErrorReport(
        category: ErrorReportCategory.questionError,
        reason: 'คำตอบเฉลยผิด',
        detail: 'ข้อ ค. น่าจะถูกกว่า',
        itemId: 'q_001',
        itemLabel: 'ข้อที่ 1 • A1',
        screenContext: 'drill_runner',
      );
      expect(reportId, 'rep_test_001');
      expect(fakeBilling.lastReport?.itemId, 'q_001');
      expect(fakeBilling.lastReport?.category, ErrorReportCategory.questionError);
      expect(userState.telemetry.countOf('error_report_submitted'), 1);

      final snap = await userState.fetchAdminDashboard();
      expect(snap.openReportsCount, 1);
      expect(snap.pendingClaimsCount, 1);

      await userState.adminResolveErrorReport(
        reportId: 'rep_1',
        status: 'resolved',
        adminNote: 'แก้เฉลยในคลังแล้ว',
      );
      expect(fakeBilling.resolvedReportStatus, 'resolved');

      await userState.adminReviewGuaranteeClaim(
        targetUid: 'uid_learner',
        claimId: 'claim_1',
        decision: 'approved',
        adminNote: 'ยืนยันใบคะแนนผ่านเกณฑ์รับประกัน',
      );
      expect(fakeBilling.reviewedClaimDecision, 'approved');
    });

    test('applyDeepLinkUri routes Landing/Webbook query links accurately', () {
      final state = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: const [],
        cards: const {},
        results: const [],
        hasEnteredApp: true,
      );

      final clusterId = bundle.taxonomy.clusters.keys.first;
      final clusterCat = bundle.taxonomy.clusters[clusterId]!.family;

      expect(
        state.applyDeepLinkUri(
          Uri.parse('https://app.baigorpor.com/?track=master&action=drill&cluster=$clusterId'),
        ),
        isTrue,
      );
      expect(state.trackId, 'master');
      expect(state.drillCategory, clusterCat);
      expect(state.drillCluster, clusterId);
      expect(state.currentTab, 1);
      expect(state.activeSession, isNotNull);

      state.applyDeepLinkUri(Uri.parse('https://app.baigorpor.com/?tab=laws'));
      expect(state.currentTab, 2);

      expect(
        state.applyDeepLinkUri(
          Uri.parse('https://baigorpor.web.app/?action=paywall&plan=season180'),
        ),
        isTrue,
      );
      expect(state.pendingPaywallPlan, 'season180');
      expect(state.takePendingPaywallPlan(), 'season180');
      expect(state.pendingPaywallPlan, isNull);
    });
  });
}

class _FakeBillingService implements BillingService {
  _FakeBillingService({this.isAdminResult = false});

  final bool isAdminResult;
  ExamPassTier? lastTier;
  ErrorReportInput? lastReport;
  String? resolvedReportStatus;
  String? reviewedClaimDecision;

  @override
  Future<Uri> createStripeCheckout({
    required ExamPassTier tier,
    required Uri returnBaseUri,
  }) async {
    lastTier = tier;
    return Uri.parse('https://checkout.stripe.com/c/pay/test_${tier.name}');
  }

  @override
  Future<String> submitGuaranteeClaim({
    required String examSitting,
    required String proofNote,
  }) async =>
      'claim_test_001';

  @override
  Future<String> submitErrorReport(ErrorReportInput input) async {
    lastReport = input;
    return 'rep_test_001';
  }

  @override
  Future<bool> checkIsAdmin() async => isAdminResult;

  @override
  Future<AdminDashboardSnapshot> fetchAdminDashboard() async =>
      AdminDashboardSnapshot.fromJson(const {
        'reports': [
          {
            'id': 'rep_1',
            'uid': 'u1',
            'userEmail': 'u1@example.com',
            'displayName': 'Learner',
            'category': 'question_error',
            'reason': 'เฉลยไม่ตรง',
            'detail': 'รายละเอียด',
            'itemId': 'q_001',
            'status': 'open',
            'adminNote': '',
            'createdAt': '2026-12-10T00:00:00Z',
            'updatedAt': '2026-12-10T00:00:00Z',
          },
        ],
        'claims': [
          {
            'claimId': 'claim_1',
            'targetUid': 'uid_learner',
            'status': 'pending_review',
            'attemptsAtClaim': 450,
            'mocksAtClaim': 3,
            'examSitting': 'ภาค ก. 2569',
            'proofNote': 'Ref 99',
            'adminNote': '',
            'createdAt': '2026-12-10T00:00:00Z',
          },
        ],
        'logs': [],
      });

  @override
  Future<AdminUserDetail> fetchAdminUserDetail(String targetUid) async =>
      AdminUserDetail(
        profile: AdminUserRecord(
          uid: targetUid,
          email: 'u1@example.com',
          displayName: 'Learner',
          isAnonymous: false,
          isAdmin: false,
        ),
      );

  @override
  Future<void> resolveErrorReport({
    required String reportId,
    required String status,
    String adminNote = '',
  }) async {
    resolvedReportStatus = status;
  }

  @override
  Future<void> reviewGuaranteeClaim({
    required String targetUid,
    required String claimId,
    required String decision,
    String adminNote = '',
  }) async {
    reviewedClaimDecision = decision;
  }

  @override
  Future<void> setUserEntitlement({
    required String targetUid,
    required String tier,
    int? days,
    String note = '',
  }) async {}

  @override
  Future<void> setAdminRole({
    required String targetUid,
    required bool isAdmin,
  }) async {}

  @override
  Future<void> verifyAppleReceipt({
    required String productId,
    required String serverVerificationData,
    String? purchaseId,
    required bool isRestore,
  }) async {}
}
