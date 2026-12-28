import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/exam_diagnosis_narrator.dart';
import '../../state/ocsc_archetypes.dart';
import '../../state/sound_service.dart';
import '../widgets/drill_result_page.dart';
import '../widgets/exam_diagnosis_sheet.dart';
import '../widgets/flashcard_popup.dart';
import '../widgets/ocsc_radar_chart.dart';
import '../widgets/report_issue_sheet.dart';
import '../widgets/result_share_card.dart';
import '../widgets/sample_exam_report_dialog.dart';
import '../widgets/scratchpad_panel.dart';
import '../widgets/sheets.dart';
import '../widgets/smart_math_text.dart';

class PracticeTab extends StatefulWidget {
  const PracticeTab({super.key, required this.state});
  final AppState state;

  @override
  State<PracticeTab> createState() => _PracticeTabState();
}

class _PracticeTabState extends State<PracticeTab> {
  String? _activeSessionId;
  final Set<int> _checkedIndices = {};
  final Set<int> _hintIndices = {};
  final Set<String> _struckKeys = {};
  Confidence _confidence = Confidence.unsure;
  int _drillStreak = 0;
  bool _showScratch = false;
  bool _autoSubmitting = false;

  void _syncSessionReset(ExamSession? session) {
    final nextId = session?.id;
    if (nextId == _activeSessionId) return;
    _activeSessionId = nextId;
    _checkedIndices.clear();
    _hintIndices.clear();
    _struckKeys.clear();
    _confidence = Confidence.unsure;
    _drillStreak = 0;
    _showScratch = false;
    _autoSubmitting = false;
  }

  String _refLabel(Item item) => item.category == 'A3' ? 'ตัวบทกฎหมาย' : 'หลักจำ & สูตร';

  Future<void> _confirmSubmitExam(BuildContext context, AppState s, ExamSession session) async {
    final k = PrepTokens.of(context);
    final total = session.items.length;
    final answered = session.answeredCount;
    final unanswered = total - answered;
    final flagged = session.flags.length;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: k.surface,
        title: const Text('ตรวจสอบก่อนส่งข้อสอบ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ตอบแล้ว: $answered / $total ข้อ'),
            if (unanswered > 0)
              Text('ยังไม่ได้ตอบ: $unanswered ข้อ', style: TextStyle(color: k.miss, fontWeight: FontWeight.w600)),
            if (flagged > 0)
              Text('ปักธงทบทวน: $flagged ข้อ', style: TextStyle(color: k.flag, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text('เมื่อส่งแล้วระบบจะตรวจคะแนนและสรุปผลผ่านเกณฑ์ 3 หมวดทันที'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'grid'), child: const Text('เปิดตารางข้อ')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: const Text('ทำต่อ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'submit'), child: const Text('ยืนยันส่งข้อสอบ')),
        ],
      ),
    );
    if (!context.mounted) return;
    if (action == 'grid') {
      await showQuestionGridSheet(context, session);
    } else if (action == 'submit') {
      await s.finishExamSession();
    }
  }

  Future<void> _confirmExitSession(
    BuildContext context,
    AppState s,
    ExamSession session, {
    required bool isDrill,
    required bool isDiagnostic,
  }) async {
    final k = PrepTokens.of(context);
    final answered = session.answeredCount;
    final total = session.items.length;

    final String title;
    final String body;
    final String confirmLabel;

    if (isDiagnostic) {
      title = 'ออกจากการวัดระดับตอนนี้?';
      body = answered > 0
          ? 'คุณตอบไปแล้ว $answered/$total ข้อ หากออกตอนนี้ผลวินิจฉัย 10 ข้อชุดนี้จะยังไม่ถูกสรุป'
          : 'ยังไม่ได้เริ่มตอบข้อใด ต้องการกลับหน้าหลักหรือไม่?';
      confirmLabel = 'ออกจากการวัดระดับ';
    } else if (isDrill) {
      title = 'ออกจากโหมดฝึกตอนนี้?';
      body = answered > 0
          ? 'คุณตอบไปแล้ว $answered/$total ข้อ (คำตอบที่กดไปแล้วจะยังบันทึกในสถิติ แต่จะไม่สร้างหน้าสรุปผลชุดนี้)'
          : 'ต้องการกลับไปยังหน้าคลังข้อสอบหรือไม่?';
      confirmLabel = 'ออก';
    } else {
      title = 'ออกจากห้องสอบชั่วคราว?';
      body = answered > 0
          ? 'ระบบจะบันทึกแบบร่างคำตอบที่ทำไว้ ($answered/$total ข้อ) เพื่อให้กลับมาทำต่อภายหลังได้'
          : 'ยังไม่ได้ตอบข้อใด ต้องการกลับไปยังหน้าคลังข้อสอบหรือไม่?';
      confirmLabel = answered > 0 ? 'บันทึก & ออก' : 'ออก';
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: k.surface,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ทำต่อ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmLabel)),
        ],
      ),
    );
    if (ok == true) {
      await s.exitActiveSession();
    }
  }

  Future<void> _confirmFinishDrillEarly(
    BuildContext context,
    AppState s,
    ExamSession session,
  ) async {
    final answered = session.answeredCount;
    final total = session.items.length;
    if (answered >= total) {
      s.finishDrillSession();
      return;
    }
    final k = PrepTokens.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: k.surface,
        title: const Text('จบชุดฝึกและดูสรุปผลตอนนี้?'),
        content: Text('คุณตอบไปแล้ว $answered จาก $total ข้อ ต้องการสรุปผลเฉพาะข้อที่ทำแล้วใช่หรือไม่?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ฝึกต่อ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('สรุปผลเลย')),
        ],
      ),
    );
    if (ok == true) {
      s.finishDrillSession();
    }
  }

  Future<void> _confirmDiscardDraft(BuildContext context, AppState s, ExamSession draft) async {
    final k = PrepTokens.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: k.surface,
        title: const Text('ลบแบบร่างข้อสอบที่ทำค้างไว้?'),
        content: Text('คำตอบที่ทำค้างไว้ใน "${draft.title}" (${draft.answeredCount}/${draft.items.length} ข้อ) จะถูกลบถาวร'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ยกเลิก')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: k.miss, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ลบทิ้ง'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.discardDraftSession();
    }
  }

  Future<void> _showDrillFeedbackSheet({
    required Item item,
    required String pickedLetter,
    required RefSection? refSection,
    required String? highlightPath,
  }) async {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final ok = item.credits(pickedLetter);
    final correctChoice = item.choices.firstWhere((c) => item.credits(c.letter), orElse: () => item.choices.first);
    final correctWhy = item.rationales[item.key.first] ?? '';
    final pickedWhy = item.rationales[pickedLetter] ?? correctWhy;

    final calibrationNote = switch ((ok, _confidence)) {
      (false, Confidence.sure) => '🎯 มั่นใจแต่พลาด — จุดนี้สมองจะจำหลักที่ถูกแม่นที่สุดหลังอ่านเฉลย!',
      (true, Confidence.sure) => '🎯 รู้จริงไม่เดาสุ่ม (มั่นใจและตอบถูก)',
      (true, Confidence.guess) => '🎲 เดาถูก — อ่านหลักจำด้านล่างให้ชัวร์ก่อนไปต่อ',
      _ => '🤔 เทียบเหตุผลเฉพาะตัวเลือกที่เลือกเพื่อเชื่อมโยงความจำ',
    };

    String? pickedTag;
    bool showAllWhy = false;
    const errorTags = [
      ('careless', 'อ่านโจทย์พลาด'),
      ('concept', 'สับสนหลัก/ข้อยกเว้น'),
      ('execution', 'คำนวณ/ศัพท์ผิด'),
      ('guess', 'กดเดา'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: k.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusPill(ok ? 'ถูกต้อง!' : 'ยังไม่ถูก (เพิ่มเข้าแฟลชการ์ดทบทวนแล้ว)', tone: ok ? Tone.pass : Tone.miss),
                    if (_drillStreak >= 1) StatusPill('🔥 Combo x$_drillStreak', tone: Tone.flag),
                    StatusPill('เลือกข้อ $pickedLetter', tone: Tone.neutral),
                  ],
                ),
                const SizedBox(height: 8),
                Text(calibrationNote, style: t.labelMedium?.copyWith(color: k.action)),
                const SizedBox(height: 12),
                PrepCard(
                  color: k.ground,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(ok ? 'เหตุผลที่ถูกต้อง' : 'ทำไมข้อ $pickedLetter ถึงยังไม่ใช่', style: t.titleSmall),
                          ),
                          TextButton(
                            onPressed: () => setModalState(() => showAllWhy = !showAllWhy),
                            child: Text(showAllWhy ? 'ซ่อนตัวเลือกอื่น' : 'ดูเหตุผลทุกข้อ'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(pickedWhy, style: t.bodyMedium?.copyWith(height: 1.5)),
                      if (!ok) ...[
                        const SizedBox(height: 10),
                        Text('คำตอบที่ถูก: ${correctChoice.letter}. ${correctChoice.text}',
                            style: t.titleSmall?.copyWith(color: k.pass)),
                        if (correctWhy.isNotEmpty && correctWhy != pickedWhy) ...[
                          const SizedBox(height: 4),
                          Text(correctWhy, style: t.bodySmall?.copyWith(height: 1.45)),
                        ],
                      ],
                      if (showAllWhy) ...[
                        Divider(height: 16, color: k.line),
                        for (final e in item.rationales.entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '${e.key}: ${e.value}',
                              style: t.bodySmall?.copyWith(color: item.credits(e.key) ? k.pass : k.ink),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                if (!ok) ...[
                  const SizedBox(height: 12),
                  Text('พลาดข้อนี้เพราะอะไร? (บันทึกฝึกคิดวิเคราะห์ตัวเอง)', style: t.labelMedium),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (tagId, tagLabel) in errorTags)
                        ChoiceChip(
                          label: Text(tagLabel),
                          selected: pickedTag == tagId,
                          onSelected: pickedTag == null
                              ? (_) async {
                                  setModalState(() => pickedTag = tagId);
                                  await widget.state.recordErrorReflection(tagId);
                                }
                              : null,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (refSection != null) ...[
                      OutlinedButton.icon(
                        onPressed: () {
                          widget.state.recordLawConsult();
                          showLawReaderSheet(ctx, refSection, highlightPath: highlightPath);
                        },
                        icon: Icon(item.category == 'A3' ? Icons.gavel_rounded : Icons.menu_book_rounded, size: 16),
                        label: Text(_refLabel(item)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('เข้าใจแล้ว'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      showErrorReportSheet(
                        context,
                        widget.state,
                        itemId: item.id,
                        itemLabel: '${item.category} • ${item.cluster}',
                        screenContext: 'drill_rationale',
                      );
                    },
                    icon: const Icon(Icons.report_problem_outlined, size: 15),
                    label: const Text('แจ้งข้อสอบหรือคำอธิบายผิดพลาด'),
                    style: TextButton.styleFrom(
                      foregroundColor: k.inkMuted,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showSectionGuide(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<String> points,
  }) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: k.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            Text(title, style: t.titleLarge),
            const SizedBox(height: 4),
            Text(subtitle, style: t.bodySmall),
            const SizedBox(height: 12),
            for (final p in points) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle_rounded, size: 18, color: k.pass),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p, style: t.bodyMedium)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('เข้าใจแล้ว'),
            ),
          ],
        ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final t = Theme.of(context).textTheme;
    _syncSessionReset(s.activeSession);
    final focusMode = s.isFocusQuizActive;
    final showDrillReport = !focusMode && s.practiceSubTab == 5 && s.lastDrillReport != null;

    // Normalize unexpected subTab indices cleanly to Hub.
    final visibleTab = focusMode
        ? 1
        : (s.practiceSubTab == 3 || s.practiceSubTab == 4 || showDrillReport)
            ? s.practiceSubTab
            : 0;

    return ListView(
      padding: EdgeInsets.fromLTRB(18, (focusMode || showDrillReport) ? 14 : 16, 18, 28),
      children: [
        if (!focusMode && !showDrillReport) ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              Text('คลังฝึก & สอบ', style: t.headlineMedium),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(value: 0, label: Text('ฝึก & สอบ')),
                  ButtonSegment(
                    value: 3,
                    label: Text(
                      s.progress.mistakes().isEmpty
                          ? 'คลังข้อผิด'
                          : 'คลังข้อผิด (${s.progress.mistakes().length})',
                    ),
                  ),
                  const ButtonSegment(value: 4, label: Text('ผลสอบ')),
                ],
                selected: {visibleTab},
                onSelectionChanged: (v) => s.setPracticeSubTab(v.first),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        switch (visibleTab) {
          1 => _buildQuiz(context, s),
          3 => _buildMistakeBank(context, s),
          4 => _buildResult(context, s),
          5 => DrillResultPage(state: s, report: s.lastDrillReport!),
          _ => _buildHub(context, s),
        },
      ],
    );
  }

  Widget _buildHub(BuildContext context, AppState s) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final byCat = s.progress.byCategory();
    final passMarks = s.progress.passMarks(track: s.trackId);
    final dueCards = s.deck.dueCount(DateTime.now());
    final flashcardTotal = dueCards > 0 ? dueCards : s.deck.size;

    (IconData, Color, Color, String) styleFor(String cat) => switch (cat) {
          'A1' => (Icons.psychology_rounded, k.action, k.actionTint, 'คณิต • อนุกรม • ภาษาไทย • ตรรกะ'),
          'A2' => (Icons.translate_rounded, k.stamp, k.stampTint, 'Grammar • Vocabulary • Reading'),
          _ => (Icons.gavel_rounded, k.pass, k.passTint, 'พ.ร.บ. 6 ฉบับหลักและจริยธรรมราชการ'),
        };

    Widget catCard(String cat, List<(String, String?)> topics) {
      final score = byCat[cat] ?? 0;
      final target = passMarks[cat] ?? 0.6;
      final pass = score >= target;
      final (icon, accent, tint, desc) = styleFor(cat);
      return PrepCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.content.taxonomy.categories[cat] ?? cat, style: t.titleMedium),
                      Text(desc, style: t.bodySmall),
                    ],
                  ),
                ),
                StatusPill(
                  s.isZeroState ? 'เริ่มฝึก' : '${(score * 100).round()}% / ${(target * 100).round()}%',
                  tone: s.isZeroState ? Tone.neutral : (pass ? Tone.pass : Tone.flag),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: s.isZeroState ? 0.04 : score.clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: k.sunken,
                color: accent,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, clusterId) in topics)
                  ActionChip(
                    avatar: Icon(Icons.play_arrow_rounded, size: 16, color: accent),
                    backgroundColor: k.ground,
                    side: BorderSide(color: k.line),
                    label: Text(label, style: t.labelLarge?.copyWith(fontSize: 13)),
                    onPressed: () {
                      if (!s.startDrill(category: cat, cluster: clusterId)) {
                        showPaywallSheet(context, state: s);
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      );
    }

    List<(String, String?)> clustersFor(String cat) => [
          for (final c in s.content.taxonomy.clusters.values)
            if (c.family == cat) (c.label, c.id),
          ('รวมทุกเรื่อง', null),
        ];

    Widget sectionHeader({required String title, required VoidCallback onInfo}) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(title, style: t.titleSmall?.copyWith(color: k.inkMuted))),
            TextButton.icon(
              onPressed: onInfo,
              icon: const Icon(Icons.info_outline_rounded, size: 16),
              label: const Text('อธิบาย'),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
          ],
        );

    final draft = s.pendingDraft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (draft != null) ...[
          PrepCard(
            color: k.actionTint,
            borderColor: k.action,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('มีข้อสอบจำลองที่ทำค้างไว้', style: t.titleSmall),
                      Text(
                        '${draft.title} • ทำแล้ว ${draft.answeredCount}/${draft.items.length} ข้อ',
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _confirmDiscardDraft(context, s, draft),
                  child: const Text('ลบทิ้ง'),
                ),
                const SizedBox(width: 4),
                FilledButton(onPressed: s.resumeDraftSession, child: const Text('ทำต่อ →')),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Section 1: Drill Studio (Locked Question Count <= 30 & Category Picker + Flashcard Pop-up)
        sectionHeader(
          title: '1. โหมดตะลุยฝึก & แฟลชการ์ด',
          onInfo: () => _showSectionGuide(
            context,
            title: 'โหมดตะลุยฝึก (Drill Studio & Combo)',
            subtitle: 'กำหนดจำนวนข้อ (สูงสุด 30 ข้อ) และเลือกหมวดที่ต้องการซ่อมได้อิสระ',
            points: const [
              'กดเลือกจำนวนข้อ (5 / 10 / 15 / 20 / 30 ข้อ) ระบบจะล็อกค่านี้ไว้ตลอดจนกว่าคุณจะเปลี่ยนเอง',
              'เลือกฝึกคละ 3 หมวด หรือเจาะจงหมวด/หัวข้อที่ต้องการโฟกัสได้ทันที',
              'ตอบปุ๊บเด้งเฉลยปั๊บ พร้อมเก็บ 🔥 Combo ต่อเนื่อง และสรุปผลเต็มหน้าพร้อมแนวทางพัฒนาตัวเองหลังจบรอบ',
              'แฟลชการ์ดช่วยพลิกทวนหลักจำและจุดพลาดบ่อยในรูปแบบป๊อปอัปภาษาไทยล้วน',
            ],
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: k.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: k.action.withValues(alpha: 0.28), width: 1.4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: k.actionTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.local_fire_department_rounded, color: k.flag, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'ตั้งค่าโหมดฝึก & เก็บ Combo',
                              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            StatusPill('ล็อกไว้ ${s.drillCountLimit} ข้อ', tone: Tone.stamp, icon: Icons.lock_rounded),
                            if (!s.hasExamPass)
                              StatusPill(
                                'โควต้าฟรี ${s.todayDrillAttemptCount()}/${Brand.freeDailyDrillLimit} ข้อ',
                                tone: s.isDailyDrillQuotaExceeded() ? Tone.miss : Tone.action,
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.bestDrillStreak > 0
                              ? 'สถิติสูงสุด: 🔥 Combo x${s.bestDrillStreak} • เลือกจำนวนข้อ & หมวดด้านล่างได้เลย'
                              : 'ตอบปุ๊บรู้เฉลยปั๊บ พร้อมหน้าวิเคราะห์จุดอ่อนหลังจบรอบ',
                          style: t.bodySmall?.copyWith(color: k.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Row 1: Locked Question Count Selector (max 30)
              Text(
                'จำนวนข้อต่อรอบ (ล็อกค่าไว้ตลอด • สูงสุด 30 ข้อ)',
                style: t.labelMedium?.copyWith(color: k.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final n in const [5, 10, 15, 20, 30])
                    _StudioSelectChip(
                      label: '$n ข้อ',
                      selected: s.drillCountLimit == n,
                      leadingIcon: s.drillCountLimit == n ? Icons.lock_rounded : null,
                      onTap: () => s.setDrillCountLimit(n),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Row 2: Category / Topic Picker
              Text(
                'เลือกหมวดที่ต้องการฝึก',
                style: t.labelMedium?.copyWith(color: k.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _StudioSelectChip(
                    label: 'คละ 3 หมวด',
                    selected: s.drillCategory == null,
                    onTap: () => s.setDrillScope(category: null, cluster: null),
                  ),
                  for (final cat in Brand.categoryOrder)
                    _StudioSelectChip(
                      label: s.content.taxonomy.categories[cat] ?? cat,
                      selected: s.drillCategory == cat,
                      onTap: () => s.setDrillScope(category: cat, cluster: null),
                    ),
                ],
              ),
              if (s.drillCategory != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (label, clusterId) in clustersFor(s.drillCategory!))
                      _StudioSelectChip(
                        label: label,
                        compact: true,
                        selected: s.drillCluster == clusterId,
                        onTap: () => s.setDrillScope(category: s.drillCategory, cluster: clusterId),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Builder(builder: (_) {
                final remFree = s.remainingFreeDrillCount();
                final quotaExceeded = s.isDailyDrillQuotaExceeded();
                final isClamped = !s.hasExamPass && !quotaExceeded && remFree < s.drillCountLimit;
                final launchCount = s.hasExamPass ? s.drillCountLimit : math.min(s.drillCountLimit, remFree);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (quotaExceeded)
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: k.stampTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: k.stamp.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.auto_graph_rounded, size: 17, color: k.stamp),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'วันนี้เก็บไปแล้ว ${Brand.freeDailyDrillLimit} ข้อ (${s.attempts.length}/${Brand.guaranteeMinAttempts} ข้อสู่ประกันสอบผ่าน) — ปลดล็อกเพื่อฝึกต่อทันทีไม่สะดุด',
                                style: t.bodySmall?.copyWith(color: k.ink, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (isClamped)
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: k.actionTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: k.action.withValues(alpha: 0.25)),
                        ),
                        child: Text(
                          'วันนี้เหลือโควต้าฝึกฟรี $remFree ข้อ (จาก ${Brand.freeDailyDrillLimit} ข้อ/วัน) — ระบบปรับรอบนี้เป็น $launchCount ข้อให้อัตโนมัติ',
                          style: t.bodySmall?.copyWith(color: k.ink, height: 1.4),
                        ),
                      ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
                      ),
                      onPressed: () {
                        if (!s.startConfiguredDrill()) {
                          showPaywallSheet(
                            context,
                            state: s,
                            triggerReason: PaywallTriggerReason.dailyQuota,
                          );
                        }
                      },
                      icon: Icon(quotaExceeded ? Icons.lock_rounded : Icons.bolt_rounded, size: 19),
                      label: Text(
                        quotaExceeded
                            ? 'ครบโควต้าฝึกฟรีวันนี้ (${Brand.freeDailyDrillLimit} ข้อ) • ปลดล็อก →'
                            : s.drillCluster != null
                                ? 'เริ่มฝึก: ${s.content.taxonomy.clusters[s.drillCluster]?.label ?? s.drillCluster} ($launchCount ข้อ) →'
                                : s.drillCategory != null
                                    ? 'เริ่มฝึก: ${s.content.taxonomy.categories[s.drillCategory] ?? s.drillCategory} ($launchCount ข้อ) →'
                                    : 'เริ่มตะลุยคละ 3 หมวด ($launchCount ข้อ) →',
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: k.surface,
          borderRadius: BorderRadius.circular(k.rLg),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: k.flagTint,
              child: Icon(Icons.style_rounded, color: k.flag),
            ),
            title: const Text('แฟลชการ์ดทบทวนความจำ'),
            subtitle: const Text('พลิกดูหลักจำ & กฎหมายที่มักเข้าใจผิดแบบป๊อปอัป'),
            trailing: StatusPill('$flashcardTotal ใบ', tone: Tone.flag),
            onTap: () => showFlashcardPopup(context, s),
          ),
        ),
        const SizedBox(height: 18),

        // Section 2: Subject & Topic Drill
        sectionHeader(
          title: '2. ฝึกด่วนรายวิชา & หัวข้อ (${s.drillCountLimit} ข้อ/รอบ)',
          onInfo: () => _showSectionGuide(
            context,
            title: 'ฝึกเจาะจงรายวิชา & หัวข้อ',
            subtitle: 'เลือกซ่อมเฉพาะจุดอ่อนจากคลัง ${s.content.active.length} ข้อ (อิงจำนวนข้อที่ล็อกไว้ด้านบน)',
            points: [
              'ระบบคัดข้อที่เคยพลาดและข้อใหม่ขึ้นมาก่อนอัตโนมัติ',
              'แถบสีแสดงความพร้อมของวิชานั้นเทียบกับเกณฑ์สอบผ่าน ก.พ.',
              'แตะที่ชิปหัวข้อด้านล่างเพื่อเข้าโหมดฝึก ${s.drillCountLimit} ข้อทันที',
            ],
          ),
        ),
        const SizedBox(height: 4),
        catCard('A1', clustersFor('A1')),
        const SizedBox(height: 10),
        catCard('A2', clustersFor('A2')),
        const SizedBox(height: 10),
        catCard('A3', clustersFor('A3')),
        const SizedBox(height: 18),

        // Section 3: Simulated Exam Arena
        sectionHeader(
          title: '3. สนามสอบจำลองเสมือนจริง (e-Exam)',
          onInfo: () => _showSectionGuide(
            context,
            title: 'สนามสอบจำลอง e-Exam (Closed-Book)',
            subtitle: 'จำลองบรรยากาศการสอบจริงของสำนักงาน ก.พ.',
            points: const [
              'ระหว่างทำข้อสอบจะไม่มีคำใบ้ ไม่มีป๊อปอัปเฉลย และซ่อนเมนูทั้งหมด',
              'จับเวลาจริง กดปักธงข้ามข้อ และเปิดตารางเลขข้อเพื่อกระโดดข้ามได้',
              'ส่งกระดาษเสร็จจะสรุปเกณฑ์ผ่านทั้ง 3 หมวด พร้อมรวมเฉลยและเก็บเข้าคลังข้อผิดให้',
            ],
          ),
        ),
        const SizedBox(height: 4),
        Material(
          color: k.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(k.rLg),
            side: BorderSide(color: k.stamp.withValues(alpha: 0.45)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: const Color(0xFF13294B),
                child: const Row(
                  children: [
                    Icon(Icons.timer_outlined, color: Color(0xFFFBBF24), size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'โหมดสอบจริง • จับเวลา & ตรวจเกณฑ์ผ่าน 3 ด่าน',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: s.isMockQuotaExceeded ? k.flagTint : k.passTint,
                  child: Icon(
                    s.isMockQuotaExceeded ? Icons.lock_clock_rounded : Icons.play_arrow_rounded,
                    color: s.isMockQuotaExceeded ? k.flag : k.pass,
                  ),
                ),
                title: Text(
                  s.hasExamPass
                      ? 'Mini Mock 30 ข้อ'
                      : s.isMockQuotaExceeded
                          ? 'Mini Mock 30 ข้อ (ครบโควต้าทดลองฟรีแล้ว)'
                          : 'Mini Mock 30 ข้อ (ทดลองฟรี ${s.remainingFreeMockCount}/${Brand.freeMockLimit} ชุด)',
                ),
                subtitle: Text(
                  s.hasExamPass
                      ? 'คละครบ 3 วิชา • 55 นาที • วัดสปีดเบื้องต้น'
                      : 'คละครบ 3 วิชา • 55 นาที • ใช้สิทธิ์แล้ว ${s.completedMockExamCount}/${Brand.freeMockLimit} ชุด',
                ),
                trailing: StatusPill(
                  s.isMockQuotaExceeded ? 'Exam Pass' : 'เริ่มสอบ →',
                  tone: s.isMockQuotaExceeded ? Tone.stamp : Tone.pass,
                ),
                onTap: () {
                  if (!s.startMockExam(count: 30)) {
                    showPaywallSheet(
                      context,
                      state: s,
                      triggerReason: PaywallTriggerReason.miniMockQuota,
                    );
                  }
                },
              ),
              Divider(height: 1, color: k.line),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: k.stampTint,
                  child: Icon(s.hasExamPass ? Icons.emoji_events_rounded : Icons.lock_rounded, color: k.stamp),
                ),
                title: Text(
                  s.hasExamPass
                      ? 'Full e-Exam ชุดที่ 1–10 (100 ข้อ / 3 ชม.)'
                      : '🔒 Full e-Exam ชุดที่ 1–10 (100 ข้อ / 3 ชม.)',
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('จำลองสนามสอบจริงเต็มเวลา + วิเคราะห์จังหวะการทำข้อสอบ'),
                    if (!s.hasExamPass)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: InkWell(
                          onTap: () => showSampleExamReportDialog(context, state: s),
                          borderRadius: BorderRadius.circular(6),
                          child: Text(
                            'ดูตัวอย่างรายงาน 100 ข้อ →',
                            style: t.labelSmall?.copyWith(
                              color: k.action,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                trailing: StatusPill(
                  s.hasExamPass ? 'เริ่มสอบ →' : 'Exam Pass',
                  tone: s.hasExamPass ? Tone.pass : Tone.stamp,
                ),
                onTap: () {
                  if (s.hasExamPass) {
                    s.startMockExam(count: 100);
                  } else {
                    showPaywallSheet(
                      context,
                      state: s,
                      triggerReason: PaywallTriggerReason.fullExam,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuiz(BuildContext context, AppState s) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final session = s.activeSession;
    if (session == null || session.items.isEmpty) {
      return const SizedBox.shrink();
    }

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final qIndex = session.index;
        final item = session.current;
        final isDrill = session.mode == SessionMode.drill;
        final isDiagnostic = session.id.startsWith('diag:');
        final isChecked = _checkedIndices.contains(qIndex);
        final showHint = _hintIndices.contains(qIndex);
        final selected = session.answers[item.id];
        final isFlagged = session.flags.contains(item.id);
        String? drillHint;
        if (isDrill && showHint) {
          final mId = item.misconceptions.values.firstOrNull;
          final pId = item.patterns.values.firstOrNull;
          drillHint = (mId != null ? s.content.taxonomy.misconceptions[mId]?.fix : null) ??
              (pId != null ? s.content.taxonomy.patterns[pId]?.studyTip : null) ??
              'ตัดตัวเลือกที่ไม่เข้าพวก แล้วเทียบกับหลักสำคัญของเรื่องนี้';
        }
        final block = item.blockId == null ? null : s.content.blocks[item.blockId];
        final exhibits = [
          for (final eid in item.exhibitIds)
            if (s.content.exhibits[eid] case final ex?) ex,
        ];
        final firstCite = ContentBundle.citedSections(item).firstOrNull;
        final refSection = firstCite == null ? null : s.content.references[firstCite.$1];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Minimal Distraction-Free Top Progress + Focus Controls
            Row(
              children: [
                IconButton(
                  tooltip: 'ออกจากโหมดทำข้อสอบ',
                  onPressed: () => _confirmExitSession(
                    context,
                    s,
                    session,
                    isDrill: isDrill,
                    isDiagnostic: isDiagnostic,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 22),
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                ),
                if (!isDrill)
                  OutlinedButton.icon(
                    onPressed: () => showQuestionGridSheet(context, session),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.grid_view_rounded, size: 15),
                    label: Text('${qIndex + 1}/${session.items.length}', style: TextStyle(fontFamily: k.fontMono, fontSize: 12.5)),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '${qIndex + 1}/${session.items.length}',
                      style: t.labelLarge?.copyWith(fontFamily: k.fontMono, color: k.inkMuted),
                    ),
                  ),
                const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (qIndex + 1) / session.items.length,
                      minHeight: 6,
                      backgroundColor: k.sunken,
                      color: k.action,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (isDrill) ...[
                  StreakBadge(streak: _drillStreak),
                  if (!isDiagnostic && session.answeredCount > 0) ...[
                    const SizedBox(width: 2),
                    TextButton(
                      onPressed: () => _confirmFinishDrillEarly(context, s, session),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 36),
                      ),
                      child: const Text('สรุปผล', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ] else if (session.timeLimit != null) ...[
                  _ExamCountdownPill(
                    session: session,
                    onTimeout: () async {
                      if (_autoSubmitting || session.finished) return;
                      _autoSubmitting = true;
                      final messenger = ScaffoldMessenger.of(context);
                      await s.finishExamSession();
                      _autoSubmitting = false;
                      messenger.showSnackBar(
                        const SnackBar(content: Text('หมดเวลาสอบ — ระบบส่งข้อสอบให้อัตโนมัติแล้ว')),
                      );
                    },
                  ),
                ],
                IconButton(
                  tooltip: 'แจ้งข้อสอบผิด/ปัญหา',
                  onPressed: () => showErrorReportSheet(
                    context,
                    s,
                    itemId: item.id,
                    itemLabel: 'ข้อที่ ${qIndex + 1} (${item.category})',
                    screenContext: isDrill ? 'drill_runner' : 'exam_runner',
                  ),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.report_problem_outlined, size: 19, color: k.inkMuted),
                ),
                IconButton(
                  tooltip: 'กระดาษทด',
                  onPressed: () => setState(() => _showScratch = !_showScratch),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.draw_rounded, size: 19, color: _showScratch ? k.action : k.inkMuted),
                ),
                if (!isDrill)
                  IconButton(
                    tooltip: 'ปักธง',
                    onPressed: session.toggleFlag,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
                    padding: EdgeInsets.zero,
                    icon: Icon(isFlagged ? Icons.flag_rounded : Icons.flag_outlined, size: 19, color: isFlagged ? k.flag : k.inkMuted),
                  ),
              ],
            ),
            if (_showScratch) const ScratchpadPanel(),
            const SizedBox(height: 8),

            if (block != null) ...[BlockIntro(block: block), const SizedBox(height: 12)],
            for (final ex in exhibits) ...[ExhibitPaper(exhibit: ex), const SizedBox(height: 12)],

            PrepCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'ข้อที่ ${qIndex + 1} • ${s.content.taxonomy.clusters[item.cluster]?.label ?? item.category}',
                    style: t.bodySmall?.copyWith(color: k.inkMuted),
                  ),
                  const SizedBox(height: 8),
                  SmartMathText(
                    text: item.stem,
                    style: t.titleMedium?.copyWith(fontSize: s.quizFontSize, height: 1.55),
                  ),
                  const SizedBox(height: 12),
                  if (isDrill && !isChecked) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: k.ground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: k.line),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('ความมั่นใจ:', style: t.labelSmall?.copyWith(color: k.inkMuted)),
                              for (final (conf, lbl) in const [
                                (Confidence.guess, '🎲 เดา'),
                                (Confidence.unsure, '🤔 ลังเล'),
                                (Confidence.sure, '🎯 มั่นใจ'),
                              ])
                                ChoiceChip(
                                  label: Text(lbl, style: const TextStyle(fontSize: 12)),
                                  visualDensity: VisualDensity.compact,
                                  selected: _confidence == conf,
                                  onSelected: (_) => setState(() => _confidence = conf),
                                ),
                            ],
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () => setState(() {
                              showHint ? _hintIndices.remove(qIndex) : _hintIndices.add(qIndex);
                            }),
                            icon: const Icon(Icons.lightbulb_outline_rounded, size: 16),
                            label: Text(showHint ? 'ซ่อนคำใบ้' : 'คำใบ้'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (isDrill && showHint && !isChecked && drillHint != null) ...[
                    PrepCard(
                      color: k.sunken,
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.lightbulb_rounded, size: 18, color: k.highlight),
                          const SizedBox(width: 8),
                          Expanded(child: Text(drillHint, style: t.bodySmall?.copyWith(height: 1.45))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  for (final c in item.choices) ...[
                    Builder(builder: (_) {
                      final strikeKey = '$qIndex:${c.letter}';
                      final isStruck = _struckKeys.contains(strikeKey);
                      ChoiceState cs = ChoiceState.idle;
                      if (isChecked && isDrill) {
                        if (item.credits(c.letter)) {
                          cs = ChoiceState.correct;
                        } else if (selected == c.letter) {
                          cs = ChoiceState.wrong;
                        }
                      } else if (isStruck) {
                        cs = ChoiceState.struck;
                      } else if (selected == c.letter) {
                        cs = ChoiceState.selected;
                      }
                      return ChoiceTile(
                        letter: c.letter,
                        state: cs,
                        semanticLabel: '${c.text}${isStruck ? " (ตัดตัวเลือก)" : ""}',
                        onTap: () async {
                          if (isDrill) {
                            if (isChecked) return;
                            HapticFeedback.lightImpact();
                            session.answer(c.letter);
                            session.lockCurrent();
                            final isRight = item.credits(c.letter);
                            final nextStreak = isRight ? _drillStreak + 1 : 0;
                            if (isRight) {
                              if (nextStreak >= 3) {
                                unawaited(SoundService.instance.playStreak());
                              } else {
                                unawaited(SoundService.instance.playCorrect());
                              }
                            } else {
                              unawaited(SoundService.instance.playWrong());
                            }
                            setState(() {
                              _checkedIndices.add(qIndex);
                              _drillStreak = nextStreak;
                            });
                            if (nextStreak > 0) s.recordDrillStreak(nextStreak);
                            unawaited(s.recordAttempt(
                              item,
                              c.letter,
                              confidence: _confidence,
                              seconds: session.seconds[item.id],
                            ));
                            await _showDrillFeedbackSheet(
                              item: item,
                              pickedLetter: c.letter,
                              refSection: refSection,
                              highlightPath: firstCite?.$2,
                            );
                            if (!mounted || s.activeSession?.id != session.id || session.finished) return;
                            if (qIndex + 1 >= session.items.length) {
                              if (isDiagnostic) {
                                await s.finishExamSession();
                              } else {
                                s.finishDrillSession();
                              }
                              return;
                            }
                            session.next();
                          } else {
                            session.answer(c.letter);
                          }
                        },
                        onToggleStrike: () => setState(() {
                          _struckKeys.contains(strikeKey) ? _struckKeys.remove(strikeKey) : _struckKeys.add(strikeKey);
                        }),
                        child: SmartMathText(
                          text: c.text,
                          style: TextStyle(fontSize: s.quizFontSize - 0.5),
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                  ],

                  if (!isDrill) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (qIndex > 0) ...[
                          OutlinedButton(
                            onPressed: session.previous,
                            child: const Text('← ก่อนหน้า'),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: FilledButton(
                            onPressed: () async {
                              if (qIndex + 1 < session.items.length) {
                                session.next();
                              } else {
                                await _confirmSubmitExam(context, s, session);
                              }
                            },
                            child: Text(
                              qIndex + 1 < session.items.length
                                  ? (selected == null ? 'ข้ามข้อนี้ →' : 'บันทึก & ถัดไป →')
                                  : 'ส่งข้อสอบ',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMistakeBank(BuildContext context, AppState s) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final misses = s.progress.mistakes();
    if (misses.isEmpty) {
      return PrepCard(
        child: Column(
          children: [
            const Text('ยังไม่มีข้อที่ตอบผิดในคลังข้อผิด 🎉'),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () {
                if (!s.startDrill()) showPaywallSheet(context, state: s);
              },
              child: const Text('ไปทำโจทย์เพิ่ม'),
            ),
          ],
        ),
      );
    }

    final byCat = <String, List<Item>>{};
    for (final item in misses) {
      byCat.putIfAbsent(item.category, () => []).add(item);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrepCard(
          color: k.ground,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('คลังข้อผิดรอเก็บตก (${misses.length} ข้อ)', style: t.titleSmall),
                    Text('จัดกลุ่มตามวิชาไว้ให้แล้ว ค่อยๆ เก็บทีละหมวดได้ไม่ต้องรีบ', style: t.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  if (!s.startMistakeReview()) showPaywallSheet(context, state: s);
                },
                child: Text('ล้างตา ${s.drillCountLimit} ข้อ →'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final cat in Brand.categoryOrder)
          if (byCat[cat]?.isNotEmpty ?? false) ...[
            Material(
              color: k.surface,
              borderRadius: BorderRadius.circular(k.rLg),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                title: Text(
                  '${s.content.taxonomy.categories[cat] ?? cat} (${byCat[cat]!.length} ข้อ)',
                  style: t.titleSmall,
                ),
                subtitle: const Text('แตะเพื่อกางดูข้อที่พลาดในหมวดนี้'),
                trailing: TextButton(
                  onPressed: () {
                    if (!s.startDrill(category: cat)) showPaywallSheet(context, state: s);
                  },
                  child: const Text('ซ่อมหมวดนี้ →'),
                ),
                children: [
                  for (var i = 0; i < byCat[cat]!.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: k.line),
                    ListTile(
                      dense: true,
                      title: Text(byCat[cat]![i].stem, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: const StatusPill('ล้างตา →', tone: Tone.miss),
                      onTap: () {
                        if (!s.startMistakeReview()) showPaywallSheet(context, state: s);
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _buildResult(BuildContext context, AppState s) {
    final res = s.lastResult;
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    if (res == null) {
      return PrepCard(
        child: Column(
          children: [
            Text('ยังไม่มีผลสอบจำลองล่าสุด', style: t.titleMedium),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () {
                if (!s.startMockExam(count: 30)) showPaywallSheet(context, state: s);
              },
              child: const Text('ลองสอบ Mini Mock 30 ข้อ'),
            ),
          ],
        ),
      );
    }
    final passMarks = s.progress.passMarks(track: s.trackId);
    final passedAll = res.passesGates(passMarks);
    final session = s.lastSession;
    final wrongItems = session == null
        ? <Item>[]
        : [
            for (final item in session.scored)
              if (!item.credits(session.answers[item.id])) item,
          ];
    final wrongByCat = <String, List<Item>>{};
    for (final item in wrongItems) {
      wrongByCat.putIfAbsent(item.category, () => []).add(item);
    }
    final diagnosis = ExamDiagnosisNarrator.forExam(state: s, result: res, session: session);
    final archetype = OcscArchetype.resolve(s);
    final rankBadge = OcscArchetype.gradeLabel(res.ratio);
    final shareByCat = <String, double>{
      for (final e in res.byCategory.entries)
        e.key: e.value.$2 == 0 ? 0.0 : e.value.$1 / e.value.$2,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrepCard(
          accentColor: passedAll ? k.pass : k.action,
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusPill(passedAll ? 'ผ่านครบทุกด่าน! 🎉' : 'ยังไม่ผ่านครบ 3 ด่าน', tone: passedAll ? Tone.pass : Tone.flag),
                  StatusPill('$rankBadge • ${archetype.iconEmoji} ${archetype.titleTh}', tone: Tone.stamp),
                ],
              ),
              const SizedBox(height: 8),
              Text('คะแนนรวม ${res.correct} / ${res.total} (${res.percent}%)', style: t.headlineSmall),
              if (wrongItems.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'ข้อที่ตอบผิดถูกส่งเข้าคลังข้อผิด (Mistake Bank) ให้ทบทวนต่อแล้ว',
                  style: t.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 16),
              OcscRadarChart(
                state: s,
                overrideByCat: shareByCat,
                overrideAccuracy: res.ratio,
              ),
              const SizedBox(height: 12),
              for (final cat in Brand.categoryOrder)
                if (res.byCategory.containsKey(cat)) ...[
                  Builder(builder: (_) {
                    final (ok, total) = res.byCategory[cat]!;
                    final ratio = total == 0 ? 0.0 : ok / total;
                    final need = passMarks[cat] ?? 0.6;
                    final pass = ratio >= need;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(s.content.taxonomy.categories[cat] ?? cat, style: t.titleSmall)),
                          const SizedBox(width: 8),
                          StatusPill(
                            '${(ratio * 100).round()}% / เป้า ${(need * 100).round()}%',
                            tone: pass ? Tone.pass : Tone.miss,
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => shareOcscResultCard(
                  context,
                  state: s,
                  percentage: res.percent,
                  subtitle: 'สนามสอบจำลอง ${res.total} ข้อ',
                  byCat: shareByCat,
                ),
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: const Text('แชร์ผลสอบ 9:16', maxLines: 1, softWrap: false),
              ),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => s.setPracticeSubTab(3),
                          child: const Text(
                            'เปิดคลังข้อผิด',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            if (!s.startMockExam(count: res.total >= 100 ? 100 : 30)) {
                              showPaywallSheet(context, state: s);
                            }
                          },
                          child: const Text(
                            'สอบใหม่อีกชุด',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => s.setTab(0),
                    child: const Text('กลับหน้าวันนี้ →', maxLines: 1, softWrap: false),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Algorithmic Mentor Diagnosis Entry Card (0-baht smart narrative)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(k.rLg),
            gradient: const LinearGradient(
              colors: [Color(0xFF13294B), Color(0xFF1E3A8A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.medical_information_rounded, color: Color(0xFFFBBF24), size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'คำวินิจฉัยผลสอบโดยอัลกอริทึม',
                          style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'วิเคราะห์สปีด จุดคานงัด และแพทเทิร์นพลาดแบบเจาะลึก',
                          style: TextStyle(color: Color(0xFFBFDBFE), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                diagnosis.executiveSummary,
                style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFBBF24),
                  foregroundColor: const Color(0xFF13294B),
                ),
                onPressed: () => showExamDiagnosisSheet(context, state: s, report: diagnosis),
                icon: const Icon(Icons.auto_stories_rounded, size: 18),
                label: const Text('กดอ่านคำวินิจฉัยฉบับเต็ม →'),
              ),
            ],
          ),
        ),
        if (wrongItems.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('รวมเฉลยข้อที่ผิด / ข้าม (${wrongItems.length} ข้อ • แตะเลือกหมวดเพื่อกางดู)', style: t.titleSmall),
          const SizedBox(height: 8),
          for (final cat in Brand.categoryOrder)
            if (wrongByCat[cat]?.isNotEmpty ?? false) ...[
              Material(
                color: k.surface,
                borderRadius: BorderRadius.circular(k.rLg),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  title: Text(
                    '${s.content.taxonomy.categories[cat] ?? cat} (${wrongByCat[cat]!.length} ข้อ)',
                    style: t.titleSmall,
                  ),
                  subtitle: const Text('แตะเพื่อเปิดอ่านเฉลยและเหตุผลทีละข้อ'),
                  children: [
                    for (var i = 0; i < wrongByCat[cat]!.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: k.line),
                      Builder(builder: (_) {
                        final item = wrongByCat[cat]![i];
                        final picked = session!.answers[item.id];
                        final correctKey = item.key.first;
                        final correctText = item.choices
                            .firstWhere((c) => c.letter == correctKey, orElse: () => item.choices.first)
                            .text;
                        final why = item.rationales[correctKey] ?? '';
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  StatusPill(
                                    picked == null ? 'ไม่ได้ตอบ' : 'ตอบ $picked (ผิด)',
                                    tone: Tone.miss,
                                  ),
                                  StatusPill('เฉลย $correctKey', tone: Tone.pass),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(item.stem, style: t.titleSmall?.copyWith(height: 1.45)),
                              const SizedBox(height: 6),
                              Text(
                                'คำตอบที่ถูก: $correctKey. $correctText',
                                style: t.bodyMedium?.copyWith(color: k.pass, fontWeight: FontWeight.w600),
                              ),
                              if (why.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(why, style: t.bodySmall?.copyWith(height: 1.45)),
                              ],
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ],
    );
  }
}

class _ExamCountdownPill extends StatefulWidget {
  const _ExamCountdownPill({required this.session, required this.onTimeout});
  final ExamSession session;
  final VoidCallback onTimeout;

  @override
  State<_ExamCountdownPill> createState() => _ExamCountdownPillState();
}

class _ExamCountdownPillState extends State<_ExamCountdownPill> {
  Timer? _timer;
  bool _triggered = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final rem = widget.session.remaining;
      if (rem != null && rem <= Duration.zero && !_triggered) {
        _triggered = true;
        widget.onTimeout();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rem = widget.session.remaining ?? Duration.zero;
    final mins = rem.inMinutes.toString().padLeft(2, '0');
    final secs = (rem.inSeconds % 60).toString().padLeft(2, '0');
    final urgent = rem.inMinutes < 5;
    return StatusPill('⏱ $mins:$secs', tone: urgent ? Tone.miss : Tone.pass);
  }
}

class _StudioSelectChip extends StatelessWidget {
  const _StudioSelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.leadingIcon,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? leadingIcon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    return Material(
      color: selected ? k.action : k.ground,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 5 : 7,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? k.action : k.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[
                Icon(
                  leadingIcon,
                  size: 13,
                  color: selected ? k.onAction : k.ink,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? k.onAction : k.ink,
                  fontSize: compact ? 11.5 : 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
