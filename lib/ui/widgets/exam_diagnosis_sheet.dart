import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';
import '../../state/exam_diagnosis_narrator.dart';
import 'flashcard_popup.dart';
import 'sheets.dart';

/// Opens a full-height comfortable reading sheet displaying the algorithmic
/// mentor-style diagnostic narrative and one-tap recommended study actions.
Future<void> showExamDiagnosisSheet(
  BuildContext context, {
  required AppState state,
  required ExamDiagnosisReport report,
}) {
  final k = PrepTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: k.ground,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => _ExamDiagnosisReader(
      parentContext: context,
      state: state,
      report: report,
    ),
  );
}

class _ExamDiagnosisReader extends StatelessWidget {
  const _ExamDiagnosisReader({
    required this.parentContext,
    required this.state,
    required this.report,
  });

  final BuildContext parentContext;
  final AppState state;
  final ExamDiagnosisReport report;

  Color _accentFor(PrepTokens k, Tone tone) => switch (tone) {
        Tone.pass => k.pass,
        Tone.miss => k.miss,
        Tone.flag => k.flag,
        Tone.action => k.action,
        Tone.stamp => k.stamp,
        Tone.neutral => k.inkMuted,
      };

  Color _tintFor(PrepTokens k, Tone tone) => switch (tone) {
        Tone.pass => k.passTint,
        Tone.miss => k.missTint,
        Tone.flag => k.flagTint,
        Tone.action => k.actionTint,
        Tone.stamp => k.stampTint,
        Tone.neutral => k.sunken,
      };

  void _runAction(BuildContext sheetContext, BuildContext parentContext, DiagnosisAction action) {
    Navigator.pop(sheetContext);
    var started = true;
    switch (action.kind) {
      case DiagnosisActionKind.drillCluster:
        started = state.startDrill(category: action.category, cluster: action.clusterId);
      case DiagnosisActionKind.drillCategory:
        started = state.startDrill(category: action.category);
      case DiagnosisActionKind.retryWrongItems:
        started = state.startCustomItemsDrill(title: 'ซ่อมข้อผิดตรงจุด', items: action.customItems);
      case DiagnosisActionKind.mistakeReview:
        started = state.startMistakeReview();
      case DiagnosisActionKind.fluencyDrill:
        started = state.startFluencyDrill();
      case DiagnosisActionKind.flashcards:
        showFlashcardPopup(parentContext, state);
      case DiagnosisActionKind.startMock:
        started = state.startMockExam(count: 30);
      case DiagnosisActionKind.configuredDrill:
        started = state.startConfiguredDrill();
    }
    if (!started && parentContext.mounted) {
      showPaywallSheet(parentContext, state: state);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final maxH = MediaQuery.sizeOf(context).height * 0.90;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH, maxWidth: 740),
      child: Column(
        children: [
          // Top sheet drag bar + editorial header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
            decoration: BoxDecoration(
              color: k.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(bottom: BorderSide(color: k.line)),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: k.actionTint, borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.medical_information_rounded, color: k.action, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(report.reportTitle, style: t.titleMedium),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                report.subtitle,
                                style: t.bodySmall?.copyWith(color: k.inkMuted),
                              ),
                              const StatusPill('วิเคราะห์ด้วยอัลกอริทึม 0 บ.', tone: Tone.neutral),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'ปิด',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Scrollable Narrative Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Executive Summary Banner
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF13294B), Color(0xFF1E3A8A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'สรุปคำวินิจฉัย • ${report.verdictLabel}',
                            style: const TextStyle(
                              color: Color(0xFFFDE68A),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          report.executiveSummary,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (lbl, val) in report.statsChips)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.11),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(lbl, style: const TextStyle(color: Color(0xFFBFDBFE), fontSize: 11)),
                                    Text(
                                      val,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Narrative Chapters
                  for (var i = 0; i < report.chapters.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Builder(builder: (_) {
                      final ch = report.chapters[i];
                      final accent = _accentFor(k, ch.tone);
                      final tint = _tintFor(k, ch.tone);
                      return Container(
                        decoration: BoxDecoration(
                          color: k.surface,
                          borderRadius: BorderRadius.circular(k.rLg),
                          border: Border.all(color: k.line),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: tint,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(ch.icon, size: 14, color: accent),
                                      const SizedBox(width: 5),
                                      Text(
                                        ch.badge,
                                        style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(ch.headline, style: t.titleMedium?.copyWith(height: 1.35)),
                            const SizedBox(height: 8),
                            for (var p = 0; p < ch.paragraphs.length; p++) ...[
                              if (p > 0) const SizedBox(height: 10),
                              Text(
                                ch.paragraphs[p],
                                style: t.bodyMedium?.copyWith(height: 1.65, color: k.ink),
                              ),
                            ],
                            if (ch.callout != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: k.actionTint,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border(left: BorderSide(color: k.action, width: 4)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.lightbulb_rounded, size: 18, color: k.action),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        ch.callout!,
                                        style: t.bodySmall?.copyWith(height: 1.55, color: k.ink),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (ch.action != null) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => _runAction(context, parentContext, ch.action!),
                                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                                  label: Text(ch.action!.label),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('เข้าใจแล้ว • กลับไปพัฒนาต่อ'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
