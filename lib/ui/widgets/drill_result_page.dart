import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';
import '../../state/exam_diagnosis_narrator.dart';
import '../../state/ocsc_archetypes.dart';
import '../../state/webbook_links.dart';
import 'exam_diagnosis_sheet.dart';
import 'flashcard_popup.dart';
import 'ocsc_radar_chart.dart';
import 'report_issue_sheet.dart';
import 'result_share_card.dart';
import 'sheets.dart';

/// Full-page actionable Drill Result report designed to help learners diagnose weak spots
/// and immediately act on them.
class DrillResultPage extends StatefulWidget {
  const DrillResultPage({super.key, required this.state, required this.report});

  final AppState state;
  final DrillSessionReport report;

  @override
  State<DrillResultPage> createState() => _DrillResultPageState();
}

class _DrillResultPageState extends State<DrillResultPage> {
  bool _wrongOnly = false;

  String _formatDuration(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    if (m == 0) return '$s วิ';
    return '$m น. ${s.toString().padLeft(2, '0')} วิ';
  }

  String _confidenceLabel(Confidence c) => switch (c) {
        Confidence.guess => '🎲 เดา',
        Confidence.unsure => '🤔 ลังเล',
        Confidence.sure => '🎯 มั่นใจ',
      };

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final s = widget.state;
    final r = widget.report;
    final wrongItems = r.wrongItems;
    final weakest = r.weakestTopic;

    final displayedReviews = _wrongOnly
        ? r.reviews.where((e) => !e.isCorrect).toList()
        : r.reviews;
    final archetype = OcscArchetype.resolve(s);
    final rankLabel = OcscArchetype.gradeLabel(r.accuracy);
    final drillByCat = <String, double>{
      for (final entry in s.progress.byCategory().entries)
        entry.key: entry.value,
    };

    final verdictColor = r.accuracy >= 0.8
        ? const Color(0xFF4ADE80)
        : r.accuracy >= 0.6
            ? const Color(0xFFFBBF24)
            : const Color(0xFFF87171);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top minimal navigation row (full-page feel + 9:16 Share Story action)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            TextButton.icon(
              onPressed: () => s.setPracticeSubTab(0),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('กลับคลังฝึก & สอบ'),
            ),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => shareOcscResultCard(
                    context,
                    state: s,
                    percentage: r.accuracyPct,
                    subtitle: r.scopeLabel,
                    byCat: drillByCat,
                  ),
                  icon: const Icon(Icons.ios_share_rounded, size: 16),
                  label: const Text('แชร์ 9:16'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                ),
                StatusPill(r.scopeLabel, tone: Tone.neutral),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 1. Hero Performance Banner
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xFF13294B), Color(0xFF1E3A8A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Bold Circular Accuracy Dial
                  Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.08),
                      border: Border.all(color: verdictColor, width: 4),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${r.accuracyPct}%',
                          style: TextStyle(
                            color: verdictColor,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                          ),
                        ),
                        Text(
                          '${r.correctCount}/${r.answeredCount} ข้อ',
                          style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: verdictColor.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                r.accuracy >= 0.8
                                    ? 'ผลงานเยี่ยม'
                                    : r.accuracy >= 0.6
                                        ? 'เกณฑ์ดี • พัฒนาได้อีก'
                                        : 'พบจุดที่ต้องซ่อม',
                                style: TextStyle(
                                  color: verdictColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (r.isNewStreakRecord)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFBBF24),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  '🏆 สถิติใหม่!',
                                  style: TextStyle(
                                    color: Color(0xFF13294B),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'สรุปผลการตะลุยฝึก',
                          style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$rankLabel • ${archetype.iconEmoji} ${archetype.titleTh}',
                          style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          r.coachHeadline,
                          style: const TextStyle(color: Color(0xFFDBEAFE), fontSize: 13, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, c) {
                  final tileWidth = c.maxWidth >= 560 ? (c.maxWidth - 24) / 4 : (c.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroStatTile(
                        width: tileWidth,
                        icon: Icons.local_fire_department_rounded,
                        iconColor: const Color(0xFFFBBF24),
                        label: 'Combo สูงสุด',
                        value: 'x${r.maxStreak}',
                        sub: 'สถิติเดิม x${s.bestDrillStreak}',
                      ),
                      _HeroStatTile(
                        width: tileWidth,
                        icon: Icons.speed_rounded,
                        iconColor: r.avgSeconds <= 90 ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24),
                        label: 'สปีดเฉลี่ย',
                        value: '${r.avgSeconds} วิ/ข้อ',
                        sub: r.avgSeconds <= 90 ? 'ไวทันเกณฑ์สอบจริง' : 'ลองเร่งสปีดอีกนิด',
                      ),
                      _HeroStatTile(
                        width: tileWidth,
                        icon: Icons.timer_outlined,
                        iconColor: const Color(0xFF93C5FD),
                        label: 'เวลาที่ใช้รวม',
                        value: _formatDuration(r.totalSeconds),
                        sub: 'ตั้งเป้า ${r.targetCount} ข้อ',
                      ),
                      _HeroStatTile(
                        width: tileWidth,
                        icon: Icons.auto_awesome_rounded,
                        iconColor: const Color(0xFFFDE68A),
                        label: 'แต้มพัฒนาทักษะ',
                        value: '+${r.xpEarned} XP',
                        sub: 'บันทึกสถิติแล้ว',
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Radar Skill Shape & Behavioral Signals
        PrepCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('แผนภาพสมรรถนะ 5 ด้าน ก.พ.', style: t.titleMedium)),
                  const SizedBox(width: 8),
                  const StatusPill('เทียบเกณฑ์ 60%', tone: Tone.pass),
                ],
              ),
              const SizedBox(height: 8),
              OcscRadarChart(
                state: s,
                overrideByCat: drillByCat,
                overrideAccuracy: r.accuracy,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Behavioral Signals ("จุดสังเกตเพื่อพัฒนาคะแนนจริง")
        PrepCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.insights_rounded, color: k.action, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('สัญญาณเพื่อพัฒนาตัวเองรอบนี้', style: t.titleMedium)),
                ],
              ),
              const SizedBox(height: 10),
              if (r.hypercorrectionCount == 0 && r.luckyGuessCount == 0 && r.slowCount == 0)
                _SignalBanner(
                  color: k.passTint,
                  accent: k.pass,
                  icon: Icons.verified_rounded,
                  title: 'สมดุลดีเยี่ยม — ไม่มีกับดักความมั่นใจผิดหรือข้ออืดช้า',
                  subtitle: r.accuracy >= 0.8
                      ? 'ความแม่นและความเร็วสอดคล้องกันดี พร้อมขยับไปลองสนามสอบจำลองได้'
                      : 'ทำได้ต่อเนื่องสม่ำเสมอ อ่านเฉลยข้อที่พลาดด้านล่างอีกนิดเพื่อเก็บเต็ม',
                )
              else ...[
                if (r.hypercorrectionCount > 0) ...[
                  _SignalBanner(
                    color: k.missTint,
                    accent: k.miss,
                    icon: Icons.warning_amber_rounded,
                    title: 'มั่นใจแต่พลาด ${r.hypercorrectionCount} ข้อ (จุดจำสับสนอันตราย)',
                    subtitle: 'ข้อที่ตอบแบบ "🎯 มั่นใจ" แต่ผิด มักเป็นจุดหลอกยอดฮิต — ส่งเข้าแฟลชการ์ดให้ทวนซ้ำอัตโนมัติแล้ว',
                  ),
                  const SizedBox(height: 8),
                ],
                if (r.luckyGuessCount > 0) ...[
                  _SignalBanner(
                    color: k.flagTint,
                    accent: k.flag,
                    icon: Icons.casino_rounded,
                    title: 'เดาถูก ${r.luckyGuessCount} ข้อ (ยังเสี่ยงในวันสอบจริง)',
                    subtitle: 'แนะนำให้กางดูเหตุผลในข้อเหล่านี้ด้านล่าง เพื่อเปลี่ยนแต้มดวงเป็นความรู้ชัวร์ 100%',
                  ),
                  const SizedBox(height: 8),
                ],
                if (r.slowCount > 0)
                  _SignalBanner(
                    color: k.actionTint,
                    accent: k.action,
                    icon: Icons.hourglass_bottom_rounded,
                    title: 'ใช้เวลาเกิน 90 วิ จำนวน ${r.slowCount} ข้อ (ระวังโดนดูดเวลา)',
                    subtitle: 'เกณฑ์สอบ ก.พ. เฉลี่ยข้อละ ~108 วิ ถ้าข้อไหนติดนานเกิน 90 วิ ควรฝึกสูตรลัดหรือข้ามก่อน',
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Per-Topic Breakdown & Improvement Tip
        if (r.topicBreakdowns.isNotEmpty) ...[
          PrepCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text('ผลแยกรายหัวข้อ (${r.topicBreakdowns.length} เรื่อง)', style: t.titleMedium),
                    Text('เรียงจากจุดที่ควรซ่อมก่อน', style: t.bodySmall?.copyWith(color: k.inkMuted)),
                  ],
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < r.topicBreakdowns.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Builder(builder: (_) {
                    final b = r.topicBreakdowns[i];
                    final tone = b.accuracy >= 0.8
                        ? Tone.pass
                        : b.accuracy >= 0.5
                            ? Tone.flag
                            : Tone.miss;
                    final barColor = b.accuracy >= 0.8
                        ? k.pass
                        : b.accuracy >= 0.5
                            ? k.flag
                            : k.miss;
                    final catLabel = s.content.taxonomy.categories[b.category] ?? b.category;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.label, style: t.titleSmall),
                                  Text(
                                    '$catLabel • ถูก ${b.correct}/${b.answered} ข้อ • เฉลี่ย ${b.avgSeconds.round()} วิ/ข้อ',
                                    style: t.bodySmall?.copyWith(color: k.inkMuted),
                                  ),
                                ],
                              ),
                            ),
                            StatusPill(
                              b.accuracy >= 0.8
                                  ? '${b.accuracyPct}% แม่นแล้ว'
                                  : b.accuracy >= 0.5
                                      ? '${b.accuracyPct}% พอใช้'
                                      : '${b.accuracyPct}% ซ่อมด่วน',
                              tone: tone,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: b.accuracy.clamp(0.06, 1.0),
                            minHeight: 7,
                            backgroundColor: k.sunken,
                            color: barColor,
                          ),
                        ),
                      ],
                    );
                  }),
                ],
                if (weakest != null && weakest.studyTip != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: k.actionTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: k.action.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lightbulb_rounded, color: k.action, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'จุดเร่งคะแนนเร็วสุด: ${weakest.label}',
                                style: t.labelLarge?.copyWith(color: k.action),
                              ),
                              const SizedBox(height: 2),
                              Text(weakest.studyTip!, style: t.bodySmall?.copyWith(height: 1.45)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 4. Action Plan ("ก้าวต่อไปที่ทำได้ทันที")
        PrepCard(
          color: k.ground,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('แผนพัฒนาทันทีหลังจบรอบนี้', style: t.titleMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (wrongItems.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () {
                        if (!s.startCustomItemsDrill(
                          title: 'ซ่อมข้อผิดรอบนี้ (${wrongItems.length} ข้อ)',
                          items: wrongItems,
                        )) {
                          showPaywallSheet(context, state: s);
                        }
                      },
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: Text('ลุยซ่อมข้อที่ผิดรอบนี้ (${wrongItems.length} ข้อ)'),
                    ),
                  if (weakest != null)
                    OutlinedButton.icon(
                      onPressed: () {
                        final isCluster = s.content.taxonomy.clusters.containsKey(weakest.key);
                        if (!s.startDrill(
                          category: isCluster ? s.content.taxonomy.clusters[weakest.key]!.family : weakest.category,
                          cluster: isCluster ? weakest.key : null,
                        )) {
                          showPaywallSheet(context, state: s);
                        }
                      },
                      icon: const Icon(Icons.gps_fixed_rounded, size: 18),
                      label: Text('เจาะบท "${weakest.label}" (${s.drillCountLimit} ข้อ)'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      if (!s.startConfiguredDrill()) {
                        showPaywallSheet(context, state: s);
                      }
                    },
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: Text('ตะลุยชุดใหม่ (${s.drillCountLimit} ข้อ)'),
                  ),
                  if (wrongItems.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () {
                        final missedReviews = r.reviews.where((rev) => !rev.isCorrect);
                        final missedCardIds = <String>{
                          for (final rev in missedReviews)
                            if ((rev.item.misconceptions[rev.pickedLetter] ??
                                    rev.item.misconceptions.values.firstOrNull)
                                case final String id)
                              id,
                        };
                        final missedCategories = missedReviews.map((rev) => rev.item.category).toSet();
                        final preferredCategory = r.scopeCategory ??
                            (missedCategories.length == 1 ? missedCategories.first : null);
                        showFlashcardPopup(
                          context,
                          s,
                          preferredCardIds: missedCardIds,
                          preferredCategory: preferredCategory,
                          contextLabel: 'ทวนเฉพาะจุดที่พลาดจากชุดนี้ (${r.scopeLabel})',
                        );
                      },
                      icon: const Icon(Icons.style_rounded, size: 18),
                      label: const Text('ทวนแฟลชการ์ด'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      final isCluster = weakest != null && s.content.taxonomy.clusters.containsKey(weakest.key);
                      final link = WebbookLinks.forTopic(
                        clusterId: isCluster ? weakest.key : null,
                        categoryId: weakest?.category ?? r.scopeCategory,
                      );
                      WebbookLinks.open(link.url);
                    },
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text('อ่านบทที่เกี่ยวข้องในตำรา'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showExamDiagnosisSheet(
                      context,
                      state: s,
                      report: ExamDiagnosisNarrator.forDrill(state: s, drill: r),
                    ),
                    icon: const Icon(Icons.auto_stories_rounded, size: 18),
                    label: const Text('อ่านคำวินิจฉัยฉบับเต็ม'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 5. Detailed Item-by-Item Review (Collapsible & Filterable)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Text('เฉลยละเอียดรายข้อ (${displayedReviews.length})', style: t.titleMedium),
            if (wrongItems.isNotEmpty)
              ChoiceChip(
                label: Text(_wrongOnly ? 'เฉพาะข้อผิด (${wrongItems.length}) ✓' : 'กรองเฉพาะข้อผิด (${wrongItems.length})'),
                selected: _wrongOnly,
                onSelected: (v) => setState(() => _wrongOnly = v),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final rev in displayedReviews) ...[
          Builder(builder: (_) {
            final item = rev.item;
            final firstCite = ContentBundle.citedSections(item).firstOrNull;
            final refSection = firstCite == null ? null : s.content.references[firstCite.$1];
            final correctKey = item.key.first;
            final correctChoice = item.choices.firstWhere(
              (c) => item.credits(c.letter),
              orElse: () => item.choices.first,
            );
            final pickedChoice = item.choices.firstWhere(
              (c) => c.letter == rev.pickedLetter,
              orElse: () => Choice(letter: rev.pickedLetter, text: ''),
            );
            final whyCorrect = item.rationales[correctKey] ?? '';
            final clusterLabel = s.content.taxonomy.clusters[item.cluster]?.label ?? item.category;

            return Material(
              color: k.surface,
              borderRadius: BorderRadius.circular(k.rLg),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: rev.isCorrect ? k.passTint : k.missTint,
                  child: Icon(
                    rev.isCorrect ? Icons.check_rounded : Icons.close_rounded,
                    size: 18,
                    color: rev.isCorrect ? k.pass : k.miss,
                  ),
                ),
                title: Text(
                  'ข้อ ${rev.index} • $clusterLabel',
                  style: t.titleSmall,
                ),
                subtitle: Text(
                  item.stem,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: k.inkMuted),
                ),
                trailing: Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (rev.seconds > 0) StatusPill('${rev.seconds} วิ', tone: rev.seconds > 90 ? Tone.flag : Tone.neutral),
                    const Icon(Icons.expand_more_rounded),
                  ],
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            StatusPill(
                              rev.isCorrect ? 'ตอบ ${rev.pickedLetter} (ถูก)' : 'ตอบ ${rev.pickedLetter} (ผิด)',
                              tone: rev.isCorrect ? Tone.pass : Tone.miss,
                            ),
                            if (!rev.isCorrect) StatusPill('เฉลย $correctKey', tone: Tone.pass),
                            if (rev.confidence != null)
                              StatusPill(_confidenceLabel(rev.confidence!), tone: Tone.neutral),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(item.stem, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.5)),
                        const SizedBox(height: 8),
                        if (!rev.isCorrect) ...[
                          Text('คุณเลือก: ${pickedChoice.letter}. ${pickedChoice.text}',
                              style: t.bodySmall?.copyWith(color: k.miss)),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          'คำตอบที่ถูก: ${correctChoice.letter}. ${correctChoice.text}',
                          style: t.bodyMedium?.copyWith(color: k.pass, fontWeight: FontWeight.w600),
                        ),
                        if (whyCorrect.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(whyCorrect, style: t.bodySmall?.copyWith(height: 1.5)),
                        ],
                        if (!rev.isCorrect && rev.misconceptionFix != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: k.ground,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('🧠 หลักจำกันพลาด: ${rev.misconceptionFix!}', style: t.bodySmall),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (refSection != null)
                              OutlinedButton.icon(
                                onPressed: () {
                                  s.recordLawConsult();
                                  showLawReaderSheet(context, refSection, highlightPath: firstCite?.$2);
                                },
                                icon: Icon(item.category == 'A3' ? Icons.gavel_rounded : Icons.menu_book_rounded, size: 16),
                                label: Text(item.category == 'A3' ? 'เปิดอ่านตัวบทกฎหมาย' : 'เปิดหลักจำ & สูตร'),
                              ),
                            TextButton.icon(
                              onPressed: () => showErrorReportSheet(
                                context,
                                s,
                                itemId: item.id,
                                itemLabel: 'ข้อ ${rev.index} • $clusterLabel',
                                screenContext: 'drill_result',
                              ),
                              icon: const Icon(Icons.report_problem_outlined, size: 15),
                              label: const Text('แจ้งข้อนี้ผิด'),
                              style: TextButton.styleFrom(foregroundColor: k.inkMuted),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _HeroStatTile extends StatelessWidget {
  const _HeroStatTile({
    required this.width,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
  });

  final double width;
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 16),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          Text(
            sub,
            style: const TextStyle(color: Color(0xFFBFDBFE), fontSize: 11),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SignalBanner extends StatelessWidget {
  const _SignalBanner({
    required this.color,
    required this.accent,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final Color color;
  final Color accent;
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall?.copyWith(color: accent)),
                const SizedBox(height: 2),
                Text(subtitle, style: t.bodySmall?.copyWith(height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
