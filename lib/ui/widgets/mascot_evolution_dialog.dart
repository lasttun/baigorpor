import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import 'sheets.dart';

/// Metadata for each of the 5 evolving Clay 3D Wichian Maat mastery ranks.
class MascotRankInfo {
  const MascotRankInfo({
    required this.level,
    required this.shortName,
    required this.title,
    required this.shortReq,
    required this.requirementSummary,
    required this.emoji,
    required this.lore,
  });

  final int level;
  final String shortName;
  final String title;
  final String shortReq;
  final String requirementSummary;
  final String emoji;
  final String lore;
}

const List<MascotRankInfo> kMascotRanks = [
  MascotRankInfo(
    level: 1,
    shortName: 'ตั้งต้น',
    title: 'น้องวิเชียรต้นอ่อน',
    shortReq: 'เริ่มฝึก 1+',
    requirementSummary: 'ลงมือทำข้อสอบหรือชุดฝึกอย่างน้อย 1 ข้อแรก',
    emoji: '🌱',
    lore:
        'ยอดต้นอ่อนสีทองบนศีรษะคือจุดเริ่มต้นของคนเตรียมสอบทุกคน จากวันที่ยังลังเลว่าจะเริ่มอ่านวิชาไหนก่อน สู่ก้าวแรกที่ได้จับแนวข้อสอบจริงด้วยตัวเอง',
  ),
  MascotRankInfo(
    level: 2,
    shortName: 'ใส่แว่น',
    title: 'น้องวิเชียรแว่นใส',
    shortReq: 'ผ่าน 1 ด่าน',
    requirementSummary: 'ทำคะแนนผ่านเกณฑ์สายสอบจริงใน 1 หมวดหลัก (อย่างน้อย 10 ข้อ)',
    emoji: '👓',
    lore:
        'สวมแว่นกรอบทองเพื่อแยกแยะโจทย์อนุกรม เงื่อนไขสัญลักษณ์ และโครงสร้างภาษาไทยได้แม่นยำขึ้น เริ่มจับทางข้อสอบ ก.พ. ออกชัดเจนในหมวดที่ถนัดที่สุด',
  ),
  MascotRankInfo(
    level: 3,
    shortName: 'พกดินสอ',
    title: 'น้องวิเชียรพกดินสอ',
    shortReq: 'ผ่าน 2 ด่าน',
    requirementSummary: 'ทำคะแนนผ่านเกณฑ์สายสอบจริงครบ 2 ใน 3 หมวดหลัก',
    emoji: '✏️',
    lore:
        'เหน็บดินสอทองคู่ใจหลังใบหูพร้อมปลอกคอสีน้ำเงินคราม ไม่ได้แค่รู้คำตอบ แต่เริ่มแยกออกว่าข้อไหนควรเก็บแต้มทันที และข้อไหนเป็นกับดักเวลาในห้องสอบ',
  ),
  MascotRankInfo(
    level: 4,
    shortName: 'ว่าที่ฯ',
    title: 'ว่าที่ข้าราชการสีกากี',
    shortReq: 'ครบ 3 ด่าน',
    requirementSummary: 'ผ่านเกณฑ์ครบทั้ง 3 ด่านหลัก หรือสอบผ่านชุดจำลอง 30 ข้อขึ้นไป',
    emoji: '🪪',
    lore:
        'สวมชุดเครื่องแบบข้าราชการสีกากีประดับอินทรธนูเรียบร้อย สะท้อนว่าพื้นฐานทั้งคิดวิเคราะห์ ภาษาอังกฤษ และกฎหมาย ผ่านด่านเกณฑ์มาตรฐาน ก.พ. ครบทุกด้านแล้ว',
  ),
  MascotRankInfo(
    level: 5,
    shortName: 'มงกุฎ',
    title: 'น้องวิเชียร มงกุฎ ก.พ.',
    shortReq: 'Mock 100',
    requirementSummary: 'สอบผ่านสนามจำลองเต็มเวลา 100 ข้อ ครบทุกเกณฑ์และผ่านครบทั้ง 3 ด่าน',
    emoji: '👑',
    lore:
        'ร่างสูงสุดแห่งความสม่ำเสมอ สวมมงกุฎทองคู่ชุดข้าราชการ พร้อมลงสนาม ก.พ. e-Exam ตัวจริงได้อย่างไร้กังวล เพราะผ่านบททดสอบความอึด 100 ข้อครบทุกเกณฑ์แล้ว',
  ),
];

/// Interactive pop-up showcase for inspecting all 5 Clay 3D Wichian Maat ranks,
/// viewing exact unlock criteria from live progress, and jumping directly into practice.
Future<void> showMascotEvolutionDialog(
  BuildContext context, {
  required AppState state,
  int? initialRank,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _MascotEvolutionDialog(
      state: state,
      initialRank: (initialRank ?? (state.masteryRank == 0 ? 1 : state.masteryRank)).clamp(1, 5),
      parentContext: context,
    ),
  );
}

class _MascotEvolutionDialog extends StatefulWidget {
  const _MascotEvolutionDialog({
    required this.state,
    required this.initialRank,
    required this.parentContext,
  });

  final AppState state;
  final int initialRank;
  final BuildContext parentContext;

  @override
  State<_MascotEvolutionDialog> createState() => _MascotEvolutionDialogState();
}

class _MascotEvolutionDialogState extends State<_MascotEvolutionDialog> {
  late int _selectedLevel = widget.initialRank;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final state = widget.state;
    final currentRank = state.masteryRank;
    final meta = kMascotRanks[_selectedLevel - 1];
    final unlocked = currentRank >= meta.level;

    final passMarks = state.progress.passMarks(track: state.trackId);
    final seals = state.progress.seals(track: state.trackId, minAnswered: 10);
    final rawCleared = seals.values.where((s) => s == SealState.cleared).length;
    final passedMiniOrMore = state.results.any((r) => r.total >= 30 && r.passesGates(passMarks));
    final effectiveCleared = (passedMiniOrMore && rawCleared < 3) ? 3 : rawCleared;
    final passedFull100 = state.results.any((r) => r.total >= 100 && r.passesGates(passMarks));
    final attemptCount = state.attempts.length;

    final byCat = state.progress.byCategory();
    String? weakestCat;
    var biggestGap = -1.0;
    for (final cat in Brand.categoryOrder) {
      final gap = (passMarks[cat] ?? 0.6) - (byCat[cat] ?? 0.0);
      if (gap > biggestGap) {
        biggestGap = gap;
        weakestCat = cat;
      }
    }
    final weakestName = state.content.taxonomy.categories[weakestCat] ?? 'จุดอ่อน';

    return Dialog(
      backgroundColor: k.surface,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Collectible Navy Stage matching Clay 3D backdrop (#122B56)
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF0E2142), Color(0xFF142E5C)],
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E3A6E),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: const Color(0xFF36558F)),
                            ),
                            child: Text(
                              'สะสมระดับน้องวิเชียร • $currentRank / 5',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'ปิด',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Illuminated Figurine Pedestal
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                          child: child,
                        ),
                      ),
                      child: Column(
                        key: ValueKey<int>(_selectedLevel),
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 152,
                                height: 152,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: unlocked
                                        ? const [Color(0xFFFDE68A), Color(0xFFD97706)]
                                        : const [Color(0xFF475569), Color(0xFF334155)],
                                  ),
                                ),
                                child: ClipOval(
                                  child: Opacity(
                                    opacity: unlocked ? 1.0 : 0.84,
                                    child: Image.asset(
                                      Brand.mascotForRank(_selectedLevel),
                                      width: 144,
                                      height: 144,
                                      fit: BoxFit.cover,
                                      cacheWidth: 512,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: -6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: unlocked ? const Color(0xFFD97706) : const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: unlocked ? const Color(0xFFFEF3C7) : const Color(0xFF64748B),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        unlocked ? Icons.verified_rounded : Icons.lock_outline_rounded,
                                        size: 13,
                                        color: unlocked ? const Color(0xFFFFFBEB) : const Color(0xFFCBD5E1),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        unlocked ? 'ระดับ ${meta.level}/5 • ปลดล็อกแล้ว' : 'ระดับ ${meta.level}/5 • รอปลดล็อก',
                                        style: TextStyle(
                                          color: unlocked ? const Color(0xFFFFFBEB) : const Color(0xFFE2E8F0),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '${meta.emoji} ${meta.title}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meta.shortReq,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Interactive 5-Stage Evolution Selector Strip
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final r in kMascotRanks)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: _RankStageChip(
                                info: r,
                                selected: r.level == _selectedLevel,
                                unlocked: currentRank >= r.level,
                                onTap: () => setState(() => _selectedLevel = r.level),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // Paper Content Body
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      meta.lore,
                      style: t.bodyMedium?.copyWith(height: 1.55, color: k.ink),
                    ),
                    const SizedBox(height: 14),

                    // Real Progress Milestone Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: k.ground,
                        borderRadius: BorderRadius.circular(k.rMd),
                        border: Border.all(color: unlocked ? k.pass.withValues(alpha: 0.45) : k.line),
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
                              runSpacing: 6,
                              children: [
                                Text('เกณฑ์การปลดล็อก', style: t.titleSmall),
                                StatusPill(
                                  unlocked ? 'ผ่านเกณฑ์แล้ว' : 'กำลังสะสมพลัง',
                                  tone: unlocked ? Tone.pass : Tone.stamp,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            meta.requirementSummary,
                            style: t.bodySmall?.copyWith(color: k.inkMuted, height: 1.45),
                          ),
                          const SizedBox(height: 10),
                          _MilestoneStatusLines(
                            selectedLevel: meta.level,
                            attemptCount: attemptCount,
                            cleared: effectiveCleared,
                            passedFull100: passedFull100,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Bottom Action Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: meta.level < 5
                              ? OutlinedButton(
                                  onPressed: () => setState(() => _selectedLevel = meta.level + 1),
                                  child: Text('ดูร่าง Lv.${meta.level + 1}', maxLines: 1, overflow: TextOverflow.ellipsis),
                                )
                              : OutlinedButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('ปิดหน้าต่าง', maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: () => _handlePrimaryCta(
                              state: state,
                              weakestCat: weakestCat,
                              effectiveCleared: effectiveCleared,
                              passedFull100: passedFull100,
                            ),
                            child: Text(
                              _primaryCtaLabel(
                                state: state,
                                weakestName: weakestName,
                                selectedLevel: meta.level,
                                effectiveCleared: effectiveCleared,
                                passedFull100: passedFull100,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _primaryCtaLabel({
    required AppState state,
    required String weakestName,
    required int selectedLevel,
    required int effectiveCleared,
    required bool passedFull100,
  }) {
    if (state.isZeroState) return 'วัดระดับ 10 ข้อฟรี';
    if ((selectedLevel == 5 || state.masteryRank >= 4) && effectiveCleared >= 3 && !passedFull100) {
      return 'ลงสนาม Mock 100 ข้อ';
    }
    if (state.masteryRank >= 5) return 'ฝึกทบทวนรักษาฟอร์ม';
    return 'ฝึก $weakestName ต่อเลย';
  }

  void _handlePrimaryCta({
    required AppState state,
    required String? weakestCat,
    required int effectiveCleared,
    required bool passedFull100,
  }) {
    final parentCtx = widget.parentContext;
    Navigator.of(context).pop();
    if (parentCtx.mounted) {
      Navigator.of(parentCtx).popUntil((route) => route.isFirst);
    }
    if (state.isZeroState) {
      state.startDiagnostic();
      return;
    }
    final shouldLaunchMock =
        (_selectedLevel == 5 || state.masteryRank >= 4) && effectiveCleared >= 3 && !passedFull100;
    final launched = shouldLaunchMock
        ? state.startMockExam(count: 100)
        : state.startDrill(category: weakestCat);
    if (!launched && parentCtx.mounted) {
      showPaywallSheet(
        parentCtx,
        state: state,
        triggerReason: shouldLaunchMock ? PaywallTriggerReason.mascotLv5 : PaywallTriggerReason.dailyQuota,
      );
    }
  }
}

class _RankStageChip extends StatelessWidget {
  const _RankStageChip({
    required this.info,
    required this.selected,
    required this.unlocked,
    required this.onTap,
  });

  final MascotRankInfo info;
  final bool selected;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1F3E76) : const Color(0xFF102447),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFFFBBF24) : const Color(0xFF28467A),
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipOval(
                  child: Opacity(
                    opacity: unlocked ? 1.0 : 0.58,
                    child: Image.asset(
                      Brand.mascotForRank(info.level),
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                    ),
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: unlocked ? const Color(0xFF16A34A) : const Color(0xFF334155),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF102447), width: 1.4),
                    ),
                    child: Icon(
                      unlocked ? Icons.check_rounded : Icons.lock_rounded,
                      size: 9.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Lv.${info.level}',
              style: TextStyle(
                color: selected ? const Color(0xFFFDE68A) : const Color(0xFFCBD5E1),
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MilestoneStatusLines extends StatelessWidget {
  const _MilestoneStatusLines({
    required this.selectedLevel,
    required this.attemptCount,
    required this.cleared,
    required this.passedFull100,
  });

  final int selectedLevel;
  final int attemptCount;
  final int cleared;
  final bool passedFull100;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;

    Widget row(String label, bool done, double fraction, String counter) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 16,
                color: done ? k.pass : k.inkMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: t.labelMedium?.copyWith(color: done ? k.ink : k.inkMuted),
                ),
              ),
              Text(
                counter,
                style: t.labelSmall?.copyWith(
                  color: done ? k.pass : k.stamp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: fraction.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: k.line,
              color: done ? k.pass : k.stamp,
            ),
          ),
        ],
      );
    }

    switch (selectedLevel) {
      case 1:
        final done = attemptCount >= 1;
        return row('ลงมือทำข้อสอบจริงอย่างน้อย 1 ข้อ', done, done ? 1.0 : 0.0, '${done ? 1 : 0}/1 ข้อ');
      case 2:
        return row('ผ่านเกณฑ์สายสอบจริงอย่างน้อย 1 หมวดหลัก', cleared >= 1, cleared / 1, '${cleared.clamp(0, 1)}/1 ด่าน');
      case 3:
        return row('ผ่านเกณฑ์สายสอบจริง 2 หมวดหลัก', cleared >= 2, cleared / 2, '${cleared.clamp(0, 2)}/2 ด่าน');
      case 4:
        return row('ผ่านเกณฑ์ครบทั้ง 3 ด่านหลัก (หรือผ่านชุด 30 ข้อ)', cleared >= 3, cleared / 3, '${cleared.clamp(0, 3)}/3 ด่าน');
      default:
        return Column(
          children: [
            row('ผ่านเกณฑ์ครบทั้ง 3 ด่านหลัก', cleared >= 3, cleared / 3, '${cleared.clamp(0, 3)}/3 ด่าน'),
            const SizedBox(height: 10),
            row('สอบผ่านชุดจำลองเต็ม 100 ข้อครบทุกเกณฑ์', passedFull100, passedFull100 ? 1.0 : 0.0, passedFull100 ? 'ผ่านแล้ว' : 'รอพิชิต'),
          ],
        );
    }
  }
}
