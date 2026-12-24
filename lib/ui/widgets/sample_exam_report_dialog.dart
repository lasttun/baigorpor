import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';
import 'sheets.dart';

/// Transparent preview of the Full e-Exam (100-question) multi-gate & pacing
/// diagnosis report so Freemium learners can experience its depth before unlocking.
Future<void> showSampleExamReportDialog(
  BuildContext context, {
  AppState? state,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _SampleExamReportDialog(parentContext: context, state: state),
  );
}

class _SampleExamReportDialog extends StatelessWidget {
  const _SampleExamReportDialog({
    required this.parentContext,
    required this.state,
  });

  final BuildContext parentContext;
  final AppState? state;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final hasPass = state?.hasExamPass ?? false;

    const sampleGates = [
      ('คิดวิเคราะห์ (A1)', '74%', 'เป้า 60%', 0.74, true),
      ('ภาษาอังกฤษ (A2)', '56%', 'เป้า 50%', 0.56, true),
      ('กฎหมาย ก.พ. (A3)', '68%', 'เป้า 60%', 0.68, true),
    ];

    return Dialog(
      backgroundColor: k.surface,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
              // Navy Header matching official Baigorpor e-Exam tone
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0E2142), Color(0xFF17366B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F3E76),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: const Color(0xFF3E63A3)),
                            ),
                            child: const Text(
                              'ตัวอย่างรายงาน • ข้อมูลจำลอง 100 ข้อ',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'ปิด',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'รายงานวินิจฉัยสนามจำลอง e-Exam (3 ชม.)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'สิ่งที่คุณจะได้รับทันทีหลังทำ Full e-Exam 100 ข้อจบ',
                      style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
                    ),
                  ],
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                    // 1. Multi-Gate Result Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: k.ground,
                        borderRadius: BorderRadius.circular(k.rMd),
                        border: Border.all(color: k.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text('ผลประเมินแยกตามเกณฑ์จริง ก.พ.', style: t.titleSmall),
                                const StatusPill('ผ่านครบ 3 ด่าน', tone: Tone.pass),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final (label, pctText, targetText, ratio, passed) in sampleGates) ...[
                            Row(
                              children: [
                                Expanded(child: Text(label, style: t.labelMedium)),
                                Text(
                                  '$pctText ($targetText)',
                                  style: t.labelSmall?.copyWith(
                                    color: passed ? k.pass : k.miss,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 6,
                                backgroundColor: k.line,
                                color: passed ? k.pass : k.miss,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 2. Time-Trap & Pacing Diagnosis
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: k.stampTint,
                        borderRadius: BorderRadius.circular(k.rMd),
                        border: Border.all(color: k.stamp.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.timer_outlined, size: 18, color: k.stamp),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'ตรวจจับกับดักเวลา (Pacing Trap)',
                                  style: t.titleSmall?.copyWith(color: k.ink),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'ตัวอย่าง: พบ 9 ข้อที่ใช้เวลาเกิน 90 วินาที ในหมวดอนุกรมและเงื่อนไขภาษา หากปักหมุดข้ามก่อนจะเหลือเวลาทวนพาร์ทกฎหมายเพิ่มขึ้น 14 นาที',
                            style: t.bodySmall?.copyWith(color: k.ink, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 3. Mistake Bank & Lv.5 Mascot Feed
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: k.ground,
                        borderRadius: BorderRadius.circular(k.rMd),
                        border: Border.all(color: k.line),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.auto_awesome_mosaic_outlined, size: 18, color: k.action),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ส่งข้อที่ตอบผิดเข้าคลังข้อผิด (SM-2) อัตโนมัติ และใช้ผลสอบผ่าน 100 ข้อปลดล็อกร่าง Lv.5 มงกุฎ ก.พ. ของน้องวิเชียร',
                              style: t.bodySmall?.copyWith(color: k.inkMuted, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: k.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('ปิดตัวอย่าง', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    if (!hasPass) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            if (parentContext.mounted) {
                              showPaywallSheet(
                                parentContext,
                                state: state,
                                triggerReason: PaywallTriggerReason.sampleReport,
                              );
                            }
                          },
                          child: const Text(
                            'ปลดล็อกสนาม 100 ข้อ →',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }
}
