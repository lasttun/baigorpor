import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../brand.dart';
import '../../state/apple_iap_service.dart';
import '../../state/app_state.dart';
import '../../state/edtech_metrics.dart';
import '../../state/entitlement.dart';
import 'sample_exam_report_dialog.dart';

Future<void> showOnboardingSheet(BuildContext context, AppState state) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  var selectedDays = state.targetDays;
  var selectedGoal = state.dailyGoalCount;

  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            Text('ตั้งเป้าหมายสอบ ก.พ.', style: t.titleLarge),
            const SizedBox(height: 4),
            Text(
              'เลือกเกณฑ์คะแนนผ่านตามระดับวุฒิ วันเตรียมตัว และเป้าเติมไฟประจำวัน',
              style: t.bodySmall,
            ),
            const SizedBox(height: 14),
            Text('ระยะเวลาเตรียมสอบถึงวันจริง', style: t.labelMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final d in const [14, 30, 48, 90])
                  ChoiceChip(
                    label: Text('$d วัน'),
                    selected: selectedDays == d,
                    onSelected: (_) {
                      setModalState(() => selectedDays = d);
                      state.setTargetDays(d);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('เป้าเติมไฟประจำวัน (ข้อ/วัน)', style: t.labelMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final g in const [5, 10, 15, 20])
                  ChoiceChip(
                    label: Text('$g ข้อ/วัน'),
                    selected: selectedGoal == g,
                    onSelected: (_) {
                      setModalState(() => selectedGoal = g);
                      state.setDailyGoalCount(g);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('เกณฑ์ผ่านระดับวุฒิ (คิดวิเคราะห์ / อังกฤษ / กฎหมาย)', style: t.labelMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: state.trackId == 'bachelor'
                      ? FilledButton(
                          onPressed: () {
                            state.setTrack('bachelor');
                            Navigator.pop(ctx);
                          },
                          child: const Text('ป.ตรี (60/50/60)'),
                        )
                      : OutlinedButton(
                          onPressed: () {
                            state.setTrack('bachelor');
                            Navigator.pop(ctx);
                          },
                          child: const Text('ป.ตรี (60/50/60)'),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: state.trackId == 'master'
                      ? FilledButton(
                          onPressed: () {
                            state.setTrack('master');
                            Navigator.pop(ctx);
                          },
                          child: const Text('ป.โท (65/50/60)'),
                        )
                      : OutlinedButton(
                          onPressed: () {
                            state.setTrack('master');
                            Navigator.pop(ctx);
                          },
                          child: const Text('ป.โท (65/50/60)'),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showLawReaderSheet(BuildContext context, RefSection section, {String? highlightPath}) {
  final k = PrepTokens.of(context);
  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: k.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.85,
      builder: (_, sc) => SingleChildScrollView(
        controller: sc,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            ReferenceView(section: section, highlightPath: highlightPath),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('เข้าใจแล้ว')),
          ],
        ),
      ),
    ),
  );
}

/// Identifies where the Paywall was triggered so copy & recommendations adapt cleanly.
enum PaywallTriggerReason {
  general,
  dailyQuota,
  miniMockQuota,
  fullExam,
  sampleReport,
  guarantee,
  mascotLv5,
}

Future<void> showPaywallSheet(
  BuildContext context, {
  AppState? state,
  PaywallTriggerReason triggerReason = PaywallTriggerReason.general,
  ExamPassTier? initialTier,
}) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  state?.recordPaywallViewed();
  final iosPricing = Brand.isAppleStorePlatform;
  final iapService = iosPricing ? AppleIapService() : null;
  var iapProductsRequested = false;
  final daysLeft = state?.targetDays ?? 48;
  final urgentSprint = state != null && daysLeft <= 35;
  var selectedTier = initialTier ?? (urgentSprint ? ExamPassTier.sprint30 : ExamPassTier.annual365);

  String priceFor(ExamPassTier tier) {
    if (iosPricing && iapService != null) {
      final live = iapService.localizedPriceFor(tier);
      if (live != null && live.isNotEmpty) return live;
    }
    return switch (tier) {
      ExamPassTier.sprint30 => iosPricing ? Brand.priceIosSprint30 : Brand.priceSprint30,
      ExamPassTier.season180 => iosPricing ? Brand.priceIosSeason180 : Brand.priceSeason180,
      ExamPassTier.annual365 => iosPricing ? Brand.priceIosAnnual365 : Brand.priceAnnual365,
      _ => '',
    };
  }

  final attemptsCount = state?.attempts.length ?? 0;
  final mocksCount = state?.completedMockExamCount ?? 0;
  final masteryRank = state?.masteryRank ?? 0;
  final remainingPassAttempts =
      (Brand.guaranteeMinAttempts - attemptsCount).clamp(0, Brand.guaranteeMinAttempts);

  final contextBanner = switch (triggerReason) {
    PaywallTriggerReason.dailyQuota =>
      'วันนี้คุณฝึกโจทย์ฟรีครบ ${Brand.freeDailyDrillLimit} ข้อแล้ว ปลดล็อกเพื่อเก็บจุดอ่อนต่อได้ทันทีโดยไม่ต้องรอพรุ่งนี้',
    PaywallTriggerReason.miniMockQuota =>
      'คุณใช้สิทธิ์ทดลอง Mini Mock 30 ข้อครบแล้ว เปิดโหมดสนามสอบไม่จำกัดทั้ง 30 ข้อและ 100 ข้อ',
    PaywallTriggerReason.fullExam || PaywallTriggerReason.sampleReport =>
      'ปลดล็อกสนามจำลอง e-Exam 100 ข้อ 3 ชม. ครบชุด 1–10 พร้อมจับกับดักเวลาและวัดเกณฑ์ 60/50/60',
    PaywallTriggerReason.mascotLv5 =>
      'ร่างสูงสุด Lv.5 มงกุฎ ก.พ. ปลดล็อกเมื่อผ่าน Full e-Exam 100 ข้อครบทุกเกณฑ์',
    PaywallTriggerReason.guarantee =>
      'Annual Pass 365 วัน มาพร้อมประกันขยายฟรีอีก 1 ปีเมื่อฝึกครบ ${Brand.guaranteeMinAttempts} ข้อและ Mock ${Brand.guaranteeMinMocks} ชุด',
    PaywallTriggerReason.general =>
      urgentSprint
          ? 'เหลืออีก $daysLeft วันก่อนสอบ แนะนำ Sprint Pass 30 วัน เพื่อให้พอดีกับโค้งสุดท้าย'
          : 'ลงทุนน้อยกว่าค่าสมัครสอบ ก.พ. 1 รอบ (330 บาท) แต่ซ้อมสนามจริงได้ครบก่อนเข้าห้องสอบ',
  };

  final plans = [
    (
      ExamPassTier.annual365,
      'Annual Pass 365 วัน + รับประกันขยายฟรี 1 ปี',
      iosPricing
          ? 'เฉลี่ยไม่ถึงวันละ 1.35 บาท • Pass Guarantee เมื่อฝึกครบ ${Brand.guaranteeMinAttempts} ข้อ & Mock ${Brand.guaranteeMinMocks} ชุด'
          : 'เฉลี่ยวันละ ~1.10 บาท • Pass Guarantee (ฝึกครบ ${Brand.guaranteeMinAttempts} ข้อ & Mock ${Brand.guaranteeMinMocks} ชุด)',
      urgentSprint ? 'คุ้มยาว' : 'แนะนำ',
    ),
    (
      ExamPassTier.season180,
      'Season Pass 180 วัน',
      iosPricing ? 'จ่ายครั้งเดียว ไม่ต่ออายุอัตโนมัติ • ครบ 1 รอบสอบ ก.พ.' : 'ถูกกว่าค่าสมัครสอบจริง 330 บาท • รองรับ PromptPay QR',
      'ยอดนิยม',
    ),
    (
      ExamPassTier.sprint30,
      'Sprint Pass 30 วัน',
      urgentSprint
          ? 'พอดีกับเวลาที่เหลืออีก $daysLeft วัน จ่ายครั้งเดียวจบ'
          : 'สำหรับสายเร่งรัดโค้งสุดท้าย จ่ายครั้งเดียวจบ',
      urgentSprint ? 'แนะนำ ($daysLeft วัน)' : '30 วัน',
    ),
  ];

  final isGuest = state?.currentUser.isGuest ?? false;
  var busy = false;
  var launchedCheckout = false;
  String? errorMsg;

  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        if (iosPricing && iapService != null && !iapProductsRequested) {
          iapProductsRequested = true;
          iapService.loadProducts().then((_) {
            if (ctx.mounted) setModalState(() {});
          }).catchError((_) {});
        }
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.88),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sticky header stays outside SingleChildScrollView so dragging
              // or tapping close (×) always dismisses effortlessly on iOS.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          color: k.line,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('ปลดล็อก Baigorpor Pass', style: t.titleLarge),
                              if (Brand.betaUnlockAll) const StatusPill('Beta: เปิดฟรีทุกฟีเจอร์', tone: Tone.pass),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'ปิดหน้าต่าง',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded, size: 22),
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                        ),
                      ],
                    ),
                    Text(
                      'จ่ายครั้งเดียวตามระยะเวลา • ไม่ตัดเงินซ้ำอัตโนมัติ • ใช้ได้สูงสุด ${Brand.maxDevicesPerPass} เครื่อง',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: k.line),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [

              // Contextual Behavioral Banner (Zeigarnik / Urgency / Curiosity)
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: k.actionTint,
                  borderRadius: BorderRadius.circular(k.rMd),
                  border: Border.all(color: k.action.withValues(alpha: 0.25)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.insights_rounded, size: 18, color: k.action),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        contextBanner,
                        style: t.bodySmall?.copyWith(color: k.ink, height: 1.45, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),

              // Endowment + Goal Gradient Progress toward Pass Guarantee
              if (state != null && !state.hasExamPass && attemptsCount > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: k.stampTint,
                    borderRadius: BorderRadius.circular(k.rMd),
                    border: Border.all(color: k.stamp.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              'สถิติที่สะสมแล้ว: $attemptsCount ข้อ • น้องวิเชียร Lv.$masteryRank/5',
                              style: t.labelMedium?.copyWith(color: k.ink, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              'ประกันสอบผ่าน ${attemptsCount.clamp(0, Brand.guaranteeMinAttempts)}/${Brand.guaranteeMinAttempts}',
                              style: t.labelSmall?.copyWith(color: k.stamp, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (attemptsCount / Brand.guaranteeMinAttempts).clamp(0.04, 1.0),
                          minHeight: 6,
                          backgroundColor: k.surface,
                          color: k.stamp,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        remainingPassAttempts > 0
                            ? 'อีก $remainingPassAttempts ข้อ และ Mock ${(Brand.guaranteeMinMocks - mocksCount).clamp(0, Brand.guaranteeMinMocks)} ชุด จะเข้าเกณฑ์ประกันขยายเวลาฟรี 1 ปีใน Annual Pass'
                            : 'จำนวนข้อครบเกณฑ์ประกันขยายฟรีแล้ว เหลือ Mock ${(Brand.guaranteeMinMocks - mocksCount).clamp(0, Brand.guaranteeMinMocks)} ชุดใน Annual Pass',
                        style: t.bodySmall?.copyWith(color: k.inkMuted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 10),
              // Quick 3-Second Free vs Pass Comparison Strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: k.ground,
                  borderRadius: BorderRadius.circular(k.rMd),
                  border: Border.all(color: k.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Text('เทียบสิทธิ์ Free กับ Pass', style: t.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text('Free', textAlign: TextAlign.center, style: t.labelSmall?.copyWith(color: k.inkMuted)),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text('Pass', textAlign: TextAlign.center, style: t.labelSmall?.copyWith(color: k.action, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final (feat, freeVal, passVal) in const [
                      ('ฝึกโจทย์เฉพาะจุด', '20 ข้อ/วัน', 'ไม่จำกัด'),
                      ('Full e-Exam 100 ข้อ', 'ล็อกอยู่', 'ชุด 1–10 ครบ'),
                      ('จับกับดักเวลา 3 ชม.', 'พรีวิวตัวอย่าง', 'วิเคราะห์ทุกข้อ'),
                      ('น้องวิเชียร Clay 3D', 'สูงสุด Lv.4', 'ครบ Lv.5 มงกุฎ'),
                    ]) ...[
                      Divider(height: 8, color: k.line.withValues(alpha: 0.6)),
                      Row(
                        children: [
                          Expanded(flex: 5, child: Text(feat, style: t.bodySmall)),
                          Expanded(
                            flex: 3,
                            child: Text(freeVal, textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: k.inkMuted, fontSize: 11.5)),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              passVal,
                              textAlign: TextAlign.center,
                              style: t.labelSmall?.copyWith(color: k.pass, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (triggerReason != PaywallTriggerReason.sampleReport) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            showSampleExamReportDialog(context, state: state);
                          },
                          icon: const Icon(Icons.visibility_outlined, size: 15),
                          label: const Text('ดูตัวอย่างรายงาน 100 ข้อ'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (final (tier, title, sub, badge) in plans) ...[
                InkWell(
                  onTap: busy ? null : () => setModalState(() => selectedTier = tier),
                  borderRadius: BorderRadius.circular(k.rMd),
                  child: PrepCard(
                    color: selectedTier == tier ? k.actionTint : k.ground,
                    borderColor: selectedTier == tier ? k.action : k.line,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(title, style: t.titleSmall),
                                  StatusPill(
                                    badge,
                                    tone: (tier == ExamPassTier.sprint30 && urgentSprint) ||
                                            (tier == ExamPassTier.annual365 && !urgentSprint)
                                        ? Tone.stamp
                                        : Tone.neutral,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(sub, style: t.bodySmall),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          priceFor(tier),
                          style: t.titleMedium?.copyWith(color: selectedTier == tier ? k.action : k.ink),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (isGuest) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: k.flagTint,
                    borderRadius: BorderRadius.circular(k.rMd),
                    border: Border.all(color: k.flag.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    'หมายเหตุ: กรุณาเข้าสู่ระบบ/เชื่อมบัญชี (อีเมล, Apple หรือ Google) ก่อนชำระเงิน เพื่อไม่ให้สิทธิ์ Pass สูญหายเมื่อเปลี่ยนเครื่อง',
                    style: t.bodySmall,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (errorMsg != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: k.missTint,
                    borderRadius: BorderRadius.circular(k.rMd),
                    border: Border.all(color: k.miss.withValues(alpha: 0.35)),
                  ),
                  child: Text(errorMsg!, style: TextStyle(color: k.miss, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 10),
              ],
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (isGuest && state != null) {
                          Navigator.pop(ctx);
                          await state.signOut(preserveGuestLocalData: true);
                          return;
                        }
                        if (iosPricing && iapService != null) {
                          if (state == null) return;
                          final messenger = ScaffoldMessenger.of(context);
                          setModalState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          final result = await iapService.purchase(
                            tier: selectedTier,
                            verifyOnServer: state.verifyAppleReceipt,
                          );
                          if (!ctx.mounted) return;
                          setModalState(() => busy = false);
                          if (result.ok) {
                            Navigator.pop(ctx);
                            messenger.showSnackBar(
                              SnackBar(content: Text('ปลดล็อก ${selectedTier.label} ผ่าน App Store เรียบร้อยแล้ว')),
                            );
                          } else if (!result.canceled && result.message != null) {
                            setModalState(() => errorMsg = result.message);
                          }
                          return;
                        }
                        if (state == null) return;
                        setModalState(() {
                          busy = true;
                          errorMsg = null;
                        });
                        try {
                          final checkoutUrl = await state.startWebCheckout(selectedTier);
                          final opened = await launchUrl(
                            checkoutUrl,
                            mode: LaunchMode.platformDefault,
                            webOnlyWindowName: kIsWeb ? '_self' : null,
                          );
                          if (!ctx.mounted) return;
                          setModalState(() {
                            busy = false;
                            launchedCheckout = opened;
                            if (!opened) {
                              errorMsg = 'ไม่สามารถเปิดหน้าชำระเงิน Stripe ได้ กรุณาอนุญาตป๊อปอัปแล้วลองใหม่';
                            }
                          });
                        } catch (e) {
                          if (!ctx.mounted) return;
                          setModalState(() {
                            busy = false;
                            errorMsg = e.toString();
                          });
                        }
                      },
                child: Text(
                  busy
                      ? (iosPricing ? 'กำลังยืนยันกับ App Store...' : 'กำลังเปิดหน้าชำระเงิน...')
                      : isGuest
                          ? 'เชื่อมบัญชีก่อนปลดล็อกสิทธิ์ →'
                          : 'ชำระเงิน ${priceFor(selectedTier)} (${iosPricing ? "App Store" : "PromptPay / บัตร"}) →',
                ),
              ),
              if (iosPricing && iapService != null && !isGuest && state != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          setModalState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          final result = await iapService.restore(
                            verifyOnServer: state.verifyAppleReceipt,
                          );
                          if (!ctx.mounted) return;
                          setModalState(() => busy = false);
                          if (result.ok) {
                            Navigator.pop(ctx);
                            messenger.showSnackBar(
                              const SnackBar(content: Text('กู้คืนสิทธิ์จาก App Store เรียบร้อยแล้ว')),
                            );
                          } else if (result.message != null) {
                            setModalState(() => errorMsg = result.message);
                          }
                        },
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: const Text('กู้คืนการซื้อ (Restore Purchases)'),
                ),
              ],
              if (launchedCheckout && state != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          setModalState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          await state.refreshEntitlement();
                          if (!ctx.mounted) return;
                          setModalState(() => busy = false);
                          if (state.entitlement.isUnlockedAt()) {
                            Navigator.pop(ctx);
                            messenger.showSnackBar(
                              SnackBar(content: Text('ปลดล็อก ${state.entitlement.tier.label} เรียบร้อยแล้ว')),
                            );
                          } else {
                            setModalState(() {
                              errorMsg = 'ยังตรวจไม่พบการชำระเงินที่เสร็จสมบูรณ์ (อาจรอ Webhook 2–5 วินาทีแล้วกดรีเฟรชอีกครั้ง)';
                            });
                          }
                        },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('ฉันชำระเงินแล้ว • รีเฟรชสิทธิ์'),
                ),
              ],
              const SizedBox(height: 8),
              if (!iosPricing)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: k.sunken.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: k.line),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF635BFF),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'stripe',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            height: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'PromptPay / บัตรผ่าน Stripe Payments (Thailand) Ltd.',
                          style: t.labelSmall?.copyWith(color: k.inkMuted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                iosPricing
                    ? 'ชำระครั้งเดียวผ่าน Apple ID ไม่ต่ออายุอัตโนมัติ • ขอคืนเงินตามเงื่อนไข App Store'
                    : 'คืนเงินได้ภายใน ${Brand.refundDays} วัน • สนามจำลอง 100 ข้อ + วิเคราะห์จุดอ่อน + แฟลชการ์ดทวนซ้ำ',
                style: t.bodySmall,
                textAlign: TextAlign.center,
              ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  ).whenComplete(() {
    iapService?.dispose();
  });
}

/// Interactive sheet displaying Pass-or-Extend Guarantee progress and claim submission.
Future<void> showGuaranteeClaimSheet(BuildContext context, AppState state) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  final g = state.guaranteeStatus;
  final sittingCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  var busy = false;
  String? errorMsg;

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: k.line, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('สิทธิ์รับประกันสอบไม่ผ่านขยายฟรี 1 ปี', style: t.titleLarge),
                            StatusPill(
                              g.hasUsedExtension
                                  ? 'ใช้สิทธิ์แล้ว'
                                  : g.isQualified
                                      ? 'เข้าเกณฑ์ยื่นขอ'
                                      : 'กำลังสะสมเกณฑ์',
                              tone: g.isQualified ? Tone.pass : Tone.neutral,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'ปิดหน้าต่าง',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, size: 22),
                        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: k.line),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
              PrepCard(
                color: k.ground,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• แพ็กเกจ Annual Pass 365 วัน: ${g.eligibleTier ? "ผ่าน" : "ยังไม่ได้เปิดแพ็กเกจ Annual"}',
                      style: t.bodySmall,
                    ),
                    Text(
                      '• ทำข้อสอบสะสม ≥ ${Brand.guaranteeMinAttempts} ข้อ: ${g.attemptsDone}/${Brand.guaranteeMinAttempts} ข้อ ${g.metAttempts ? "✓" : ""}',
                      style: t.bodySmall,
                    ),
                    Text(
                      '• ทำข้อสอบจำลอง (Mock) ≥ ${Brand.guaranteeMinMocks} ชุด: ${g.mocksDone}/${Brand.guaranteeMinMocks} ชุด ${g.metMocks ? "✓" : ""}',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (g.isQualified) ...[
                TextField(
                  controller: sittingCtrl,
                  decoration: InputDecoration(
                    labelText: 'รอบสอบ ก.พ. ที่เข้าสอบ (เช่น ภาค ก. 2569 รอบ 1)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'ข้อมูลอ้างอิงผลคะแนน / เลขที่อ้างอิงใบแจ้งผล',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: TextStyle(color: k.miss, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (sittingCtrl.text.trim().isEmpty) {
                            setModalState(() => errorMsg = 'กรุณาระบุรอบสอบที่เข้าสอบ');
                            return;
                          }
                          final messenger = ScaffoldMessenger.of(context);
                          setModalState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          try {
                            final claimId = await state.submitGuaranteeClaim(
                              examSitting: sittingCtrl.text,
                              proofNote: noteCtrl.text,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            messenger.showSnackBar(
                              SnackBar(content: Text('ส่งคำขอรับประกันแล้ว (รหัสอ้างอิง: $claimId)')),
                            );
                          } catch (e) {
                            if (!ctx.mounted) return;
                            setModalState(() {
                              busy = false;
                              errorMsg = e.toString();
                            });
                          }
                        },
                  child: Text(busy ? 'กำลังส่งคำขอ...' : 'ยื่นขอขยายเวลา Pass ฟรี 1 ปี →'),
                ),
              ] else ...[
                Text(
                  g.hasUsedExtension
                      ? 'คุณได้ใช้สิทธิ์ขยายเวลาฟรีครบ 1 ครั้งสำหรับบัญชีนี้แล้ว'
                      : 'เมื่อซ้อมครบทั้ง 3 เงื่อนไขแล้ว สามารถกลับมากดยื่นผลคะแนนในหน้านี้ได้ทันที',
                  style: t.bodySmall,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('ปิด'),
                ),
              ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showQuestionGridSheet(BuildContext context, ExamSession session) {
  final k = PrepTokens.of(context);
  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: k.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 5,
                decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text('ตัวนำทางข้อสอบ (${session.answeredCount}/${session.items.length})', style: Theme.of(ctx).textTheme.titleMedium),
                Text('ปักธงสีส้ม (${session.flags.length})', style: Theme.of(ctx).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: QuestionGrid(
                  count: session.items.length,
                  stateOf: (n) {
                    final i = n - 1;
                    if (i == session.index) return CellState.current;
                    if (session.answers.containsKey(session.items[i].id)) return CellState.answered;
                    return CellState.open;
                  },
                  flagged: {
                    for (var i = 0; i < session.items.length; i++)
                      if (session.flags.contains(session.items[i].id)) i + 1,
                  },
                  onTap: (n) {
                    session.goTo(n - 1);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showInsightsSheet(BuildContext context, AppState state) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  final confidentMisses = state.progress.confidentMisses().length;
  final fluency = state.fluencyReport;
  final calibration = state.calibrationReport;
  final focus = state.progress.focus(n: 2);
  final (preRate, recentRate) = state.masteryGain();
  final errorTags = state.errorTagCounts;
  const tagLabels = {
    'careless': 'อ่านโจทย์พลาด',
    'concept': 'สับสนหลัก/ข้อยกเว้น',
    'execution': 'คำนวณ/ศัพท์ผิด',
    'guess': 'กดเดา',
  };

  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.88),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: k.line, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text('วิเคราะห์จุดพลาด & Pacing', style: t.titleLarge)),
                    IconButton(
                      tooltip: 'ปิดหน้าต่าง',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, size: 22),
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    ),
                  ],
                ),
                Text('สรุปพฤติกรรมการทำข้อสอบเพื่อปิดจุดบอดก่อนเข้าสนามจริง', style: t.bodySmall),
              ],
            ),
          ),
          Divider(height: 1, color: k.line),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
            PrepCard(
              color: k.ground,
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('พัฒนาการ Pre → ล่าสุด (Learning Gain)', style: t.titleSmall),
                        Text(
                          (preRate == null || recentRate == null)
                              ? 'ทำอย่างน้อย 6 ข้อเพื่อเปรียบเทียบความแม่นยำช่วงต้น vs ล่าสุด'
                              : 'ช่วงเริ่มต้น ${(preRate * 100).round()}% → ช่วงล่าสุด ${(recentRate * 100).round()}%',
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (preRate != null && recentRate != null)
                    StatusPill(
                      '${recentRate >= preRate ? '+' : ''}${((recentRate - preRate) * 100).round()}%',
                      tone: recentRate >= preRate ? Tone.pass : Tone.flag,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (errorTags.isNotEmpty) ...[
              PrepCard(
                color: k.ground,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('สาเหตุที่พลาด (Metacognition Log)', style: t.titleSmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final e in errorTags.entries)
                          StatusPill('${tagLabels[e.key] ?? e.key}: ${e.value}', tone: Tone.neutral),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          PrepCard(
            color: k.ground,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Hypercorrection (มั่นใจแต่ผิด)', style: t.titleSmall),
                    StatusPill('$confidentMisses ข้อ', tone: confidentMisses > 0 ? Tone.miss : Tone.pass),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'ข้อที่คุณมั่นใจแต่ตอบผิดเป็นจุดที่สมองจะจำแม่นที่สุดเมื่อได้ทบทวนซ้ำ',
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          PrepCard(
            color: k.ground,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('ความแม่นของการประเมินตัวเอง (Calibration)', style: t.titleSmall),
                    StatusPill(
                      calibration.tendency.label,
                      tone: switch (calibration.tendency) {
                        CalibrationTendency.wellCalibrated => Tone.pass,
                        CalibrationTendency.overconfident => Tone.miss,
                        CalibrationTendency.underconfident => Tone.action,
                        CalibrationTendency.insufficientData => Tone.neutral,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  calibration.brierScore == null
                      ? 'ฝึกโหมด Drill พร้อมเลือกความมั่นใจอย่างน้อย 5 ข้อเพื่อคำนวณ Brier Score'
                      : 'Brier Score: ${calibration.brierScore!.toStringAsFixed(2)} (เข้าใกล้ 0 ยิ่งแม่น) • จาก ${calibration.totalRated} ข้อ',
                  style: t.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final b in calibration.buckets) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 92,
                          child: Text(
                            switch (b.confidence) {
                              Confidence.guess => '🎲 เดา (${b.total})',
                              Confidence.unsure => '🤔 ไม่แน่ใจ (${b.total})',
                              Confidence.sure => '🎯 มั่นใจ (${b.total})',
                            },
                            style: t.bodySmall,
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: b.total == 0 ? 0 : b.accuracy,
                              minHeight: 6,
                              backgroundColor: k.sunken,
                              color: b.accuracy >= b.expectedAccuracy ? k.pass : k.flag,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 38,
                          child: Text(
                            b.total == 0 ? '-' : '${(b.accuracy * 100).round()}%',
                            textAlign: TextAlign.right,
                            style: t.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          PrepCard(
            color: k.ground,
            padding: const EdgeInsets.all(14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Time-Trap (> 90 วิ/ข้อ)', style: t.titleSmall),
                      Text(
                        fluency.timedCount == 0
                            ? 'ยังไม่มีข้อมูลจับเวลา'
                            : 'เฉลี่ย ${fluency.averageSeconds} วินาที/ข้อ จาก ${fluency.timedCount} ข้อ',
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  '${fluency.timeTrapCount} ข้อ',
                  tone: fluency.timeTrapCount > 0 ? Tone.flag : Tone.pass,
                ),
              ],
            ),
          ),
          if (focus.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('หมวดที่ควรฝึกเสริม', style: t.labelLarge),
            const SizedBox(height: 6),
            for (final f in focus)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text(f.cluster.label, style: t.bodyMedium)),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        if (!state.startDrill(cluster: f.cluster.id)) {
                          showPaywallSheet(context, state: state);
                        }
                      },
                      child: const Text('ฝึกหมวดนี้ →'),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          if (fluency.slowCorrectItemIds.isNotEmpty) ...[
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                if (!state.startFluencyDrill()) {
                  showPaywallSheet(context, state: state);
                }
              },
              icon: const Icon(Icons.speed_rounded, size: 18),
              label: Text('ฝึกสปีดข้อ Time-Trap (${fluency.slowCorrectItemIds.length} ข้อ)'),
            ),
            const SizedBox(height: 8),
          ],
          if (confidentMisses > 0)
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                if (!state.startMistakeReview()) {
                  showPaywallSheet(context, state: state);
                }
              },
              child: const Text('ล้างตาข้อผิดเลย →'),
            )
          else
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ปิด'),
            ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
