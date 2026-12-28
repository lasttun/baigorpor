import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/achievements.dart';
import '../../state/app_state.dart';
import '../../state/exam_diagnosis_narrator.dart';
import '../../state/ocsc_archetypes.dart';
import '../../state/webbook_links.dart';
import '../screens/profile_screen.dart';
import '../widgets/badge_artwork.dart';
import '../widgets/exam_diagnosis_sheet.dart';
import '../widgets/flashcard_popup.dart';
import '../widgets/mascot_evolution_dialog.dart';
import '../widgets/ocsc_radar_chart.dart';
import '../widgets/sample_exam_report_dialog.dart';
import '../widgets/sheets.dart';
import '../widgets/user_avatar.dart';

enum _BadgeSortMode {
  closest('ใกล้ปลดล็อก'),
  unlockedFirst('ปลดล็อกแล้ว'),
  rarest('หายากสุด (%)');

  const _BadgeSortMode(this.label);
  final String label;
}

class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key, required this.state});
  final AppState state;

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  AchievementCategory? _selectedCategory;
  _BadgeSortMode _sortMode = _BadgeSortMode.unlockedFirst;
  bool _showAllClusters = false;
  bool _showAllBadges = false;

  void _launchBadgeQuest(BuildContext context, AppState state, EdTechAchievement badge) {
    var started = true;
    switch (badge.id) {
      case 'meta_baseline':
      case 'meta_calibrated':
        started = state.startConfiguredDrill();
      case 'meta_hyper':
      case 'mast_remediate':
        started = state.startMistakeReview();
      case 'srs_recall':
      case 'srs_spacing':
        showFlashcardPopup(context, state);
      case 'srs_interleave':
        started = state.startInterleavedDrill();
      case 'mast_law':
        state.setTab(2);
      case 'mast_gate':
      case 'pace_eexam':
        started = state.startMockExam(count: 30);
      case 'pace_fluency':
        started = state.fluencyReport.slowCorrectItemIds.isNotEmpty
            ? state.startFluencyDrill()
            : state.startConfiguredDrill();
      default:
        state.setTab(1);
    }
    if (!started) showPaywallSheet(context, state: state);
  }

  Future<void> _showBadgeDetailSheet(BuildContext context, AppState state, AchievementProgress item) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final b = item.badge;
    final unlocked = item.unlocked;
    final rareColor = b.rarityTier == AchievementRarityTier.ultraRare ? const Color(0xFFF59E0B) : k.stamp;

    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: k.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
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
            const SizedBox(height: 16),
            Center(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: b.isRare
                      ? Border.all(color: rareColor.withValues(alpha: unlocked ? 0.9 : 0.45), width: 3)
                      : null,
                  boxShadow: unlocked && b.isRare
                      ? [BoxShadow(color: rareColor.withValues(alpha: 0.35), blurRadius: 22)]
                      : null,
                ),
                child: BoldGeometricBadge(badgeId: b.id, unlocked: unlocked, size: 78),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  StatusPill(b.category.label, tone: Tone.neutral),
                  StatusPill(
                    b.rarityTier.label,
                    tone: b.isRare ? Tone.flag : Tone.action,
                  ),
                  StatusPill(
                    unlocked ? 'ปลดล็อกแล้ว ✓' : 'ยังไม่ปลดล็อก',
                    tone: unlocked ? Tone.pass : Tone.neutral,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(b.title, style: t.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(b.description, style: t.bodyMedium?.copyWith(height: 1.5), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            PrepCard(
              color: k.ground,
              padding: const EdgeInsets.all(14),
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
                        Text('สถิติผู้สอบทั่วประเทศ', style: t.labelMedium),
                        Text(
                          '${b.rarity} ปลดล็อกตรานี้แล้ว',
                          style: t.titleSmall?.copyWith(color: b.isRare ? rareColor : k.action),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (b.rarityPercent / 100).clamp(0.02, 1.0),
                      minHeight: 7,
                      backgroundColor: k.sunken,
                      color: b.isRare ? rareColor : k.action,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    state.hasLiveCohortRarity
                        ? 'คำนวณจากฐานผู้สอบจริง ${state.cohortSampleSize} คน (อัปเดตทุก 24 ชม.)'
                        : 'อ้างอิงจากเกณฑ์มาตรฐานช่วงเปิดตัว (จะสลับเป็น % สดเมื่อครบ 20 คนขึ้นไป)',
                    style: t.bodySmall?.copyWith(color: k.inkMuted),
                  ),
                  Divider(height: 18, color: k.line),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text('ความคืบหน้าของคุณ', style: t.labelMedium),
                        Text('${item.clamped} / ${b.max}', style: t.titleSmall),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: item.fraction,
                      minHeight: 7,
                      backgroundColor: k.sunken,
                      color: unlocked ? k.pass : k.action,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('ปิด'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _launchBadgeQuest(context, state, b);
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(unlocked ? 'ทำซ้ำเพื่อรักษาฟอร์ม' : 'ไปทำภารกิจปลดล็อก →'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final rank = state.masteryRank;
    final confidentMisses = state.progress.confidentMisses().length;
    final totalAttempts = state.attempts.length;
    final allBadges = state.achievements;
    final unlockedCount = allBadges.where((b) => b.unlocked).length;
    final rareUnlockedCount = allBadges.where((b) => b.unlocked && b.badge.isRare).length;
    final pct = allBadges.isEmpty ? 0 : ((unlockedCount / allBadges.length) * 100).round();
    final filteredBadges = (_selectedCategory == null
            ? [...allBadges]
            : allBadges.where((b) => b.badge.category == _selectedCategory).toList())
      ..sort((a, b) => switch (_sortMode) {
            _BadgeSortMode.unlockedFirst =>
              (b.unlocked ? 1 : 0).compareTo(a.unlocked ? 1 : 0) != 0
                  ? (b.unlocked ? 1 : 0).compareTo(a.unlocked ? 1 : 0)
                  : a.badge.rarityPercent.compareTo(b.badge.rarityPercent),
            _BadgeSortMode.closest => b.fraction.compareTo(a.fraction),
            _BadgeSortMode.rarest => a.badge.rarityPercent.compareTo(b.badge.rarityPercent),
          });

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Text('ความก้าวหน้า', style: t.headlineMedium),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfileScreen(state: state)),
              ),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('ตั้งค่า & บัญชี'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Premier Account Profile Card
        InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ProfileScreen(state: state)),
          ),
          borderRadius: BorderRadius.circular(k.rLg),
          child: PrepCard(
            child: Row(
              children: [
                UserAvatar(state: state, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(state.currentUser.displayName, style: t.titleSmall),
                      Text(state.currentUser.email, style: t.bodySmall),
                      const SizedBox(height: 4),
                      Builder(builder: (_) {
                        final arch = OcscArchetype.resolve(state);
                        return Text(
                          '${arch.iconEmoji} ${arch.titleTh} • ${arch.badgeLabel}',
                          style: t.labelSmall?.copyWith(color: k.action),
                        );
                      }),
                    ],
                  ),
                ),
                StatusPill(
                  state.currentUser.isGuest ? 'Guest' : state.currentUser.provider.label,
                  tone: state.currentUser.isGuest ? Tone.neutral : Tone.pass,
                ),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 5-Rank Mascot Medallions
        PrepCard(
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
                    Text('สะสมระดับ "น้องวิเชียร" ($rank / 5)', style: t.titleSmall),
                    InkWell(
                      onTap: () => showMascotEvolutionDialog(context, state: state),
                      borderRadius: BorderRadius.circular(999),
                      child: const StatusPill('แตะดูทุกร่าง • ตามผลสอบจริง', tone: Tone.stamp),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in kMascotRanks)
                      SizedBox(
                        width: (c.maxWidth - 32) / (c.maxWidth > 500 ? 5 : 3),
                        child: Opacity(
                          opacity: rank >= r.level ? 1.0 : 0.48,
                          child: InkWell(
                            onTap: () => showMascotEvolutionDialog(
                              context,
                              state: state,
                              initialRank: r.level,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                              decoration: BoxDecoration(
                                color: rank >= r.level ? k.stampTint : k.ground,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: rank >= r.level ? k.stamp : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                children: [
                                  SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        ClipOval(
                                          child: Image.asset(
                                            Brand.mascotForRank(r.level),
                                            width: 48,
                                            height: 48,
                                            fit: BoxFit.cover,
                                            cacheWidth: 256,
                                          ),
                                        ),
                                        Positioned(
                                          right: -4,
                                          bottom: -2,
                                          child: Container(
                                            width: 22,
                                            height: 22,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: k.surface,
                                              shape: BoxShape.circle,
                                              border: Border.all(color: k.stamp, width: 1.4),
                                            ),
                                            child: Text(r.emoji, style: const TextStyle(fontSize: 11)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('${r.level}. ${r.shortName}', style: t.labelMedium, overflow: TextOverflow.ellipsis),
                                  Text(r.shortReq, style: t.bodySmall?.copyWith(fontSize: 11), overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Algorithmic Diagnostic Engine (Deterministic Non-AI Bayesian + Recency Model)
        _buildAlgorithmicDiagnosisCard(context, state),
        const SizedBox(height: 14),

        // Steam-Style EdTech 12-Badge Trophy Room
        PrepCard(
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('เหรียญตราความสำเร็จ', style: t.titleSmall),
                        Text(
                          'ปลดล็อก $unlockedCount/${allBadges.length} ตรา ($pct%) • ${state.hasLiveCohortRarity ? "สถิติจริงจากผู้สอบ ${state.cohortSampleSize} คน" : "แตะที่ตราเพื่อดูสถิติ % & ภารกิจ"}',
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (rareUnlockedCount > 0)
                          StatusPill('✨ หายาก $rareUnlockedCount', tone: Tone.flag),
                        PopupMenuButton<_BadgeSortMode>(
                          tooltip: 'เรียงลำดับตรา',
                          initialValue: _sortMode,
                          onSelected: (m) => setState(() => _sortMode = m),
                          itemBuilder: (_) => [
                            for (final m in _BadgeSortMode.values)
                              PopupMenuItem(value: m, child: Text('เรียง: ${m.label}')),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: k.ground,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: k.line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.sort_rounded, size: 14, color: k.inkMuted),
                                const SizedBox(width: 4),
                                Text(_sortMode.label, style: t.labelSmall),
                                Icon(Icons.arrow_drop_down_rounded, size: 16, color: k.inkMuted),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: allBadges.isEmpty ? 0 : unlockedCount / allBadges.length,
                  minHeight: 8,
                  backgroundColor: k.sunken,
                  color: k.pass,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FilterChip(
                    label: Text('ทั้งหมด (${allBadges.length})'),
                    shape: const StadiumBorder(),
                    side: BorderSide(color: _selectedCategory == null ? Colors.transparent : k.line),
                    selected: _selectedCategory == null,
                    onSelected: (_) => setState(() => _selectedCategory = null),
                  ),
                  for (final cat in AchievementCategory.values)
                    FilterChip(
                      label: Text(cat.label),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: _selectedCategory == cat ? Colors.transparent : k.line),
                      selected: _selectedCategory == cat,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              for (final item in (_selectedCategory == null && !_showAllBadges ? filteredBadges.take(3) : filteredBadges)) ...[
                _SteamBadgeRow(
                  item: item,
                  onTap: () => _showBadgeDetailSheet(context, state, item),
                ),
                const SizedBox(height: 8),
              ],
              if (_selectedCategory == null && filteredBadges.length > 3)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _showAllBadges = !_showAllBadges),
                    child: Text(_showAllBadges ? 'ย่อรายการตรา ▴' : 'ดูตราทั้งหมด ${filteredBadges.length} เหรียญ ▾'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Pure Analytics & Account Shortcut (Settings cleanly separated in ProfileScreen)
        Material(
          color: k.surface,
          borderRadius: BorderRadius.circular(k.rLg),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: k.missTint,
                  child: Icon(Icons.psychology_rounded, color: k.miss, size: 20),
                ),
                title: const Text('วิเคราะห์จุดพลาด & ความมั่นใจ'),
                subtitle: Text('ทำแล้ว $totalAttempts ข้อ • มั่นใจแต่พลาด $confidentMisses ข้อ'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showInsightsSheet(context, state),
              ),
              if (!state.hasExamPass) ...[
                Divider(height: 1, color: k.line),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: k.stampTint,
                    child: Icon(Icons.assignment_outlined, color: k.stamp, size: 20),
                  ),
                  title: const Text('ดูตัวอย่างรายงานสนามจริง 100 ข้อ'),
                  subtitle: const Text('พรีวิวเกณฑ์ 3 วิชาและระบบจับกับดักเวลาใน 3 ชม.'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showSampleExamReportDialog(context, state: state),
                ),
              ],
              Divider(height: 1, color: k.line),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: k.actionTint,
                  child: Icon(Icons.tune_rounded, color: k.action, size: 20),
                ),
                title: const Text('ตั้งค่าการอ่าน แพ็กเกจ & บัญชี'),
                subtitle: Text(
                  'ตัวอักษร ${state.quizFontSize.round()}pt • ${state.themeMode == ThemeMode.dark ? "โหมดกลางคืน" : "โหมดกลางวัน"} • สิทธิ์การใช้งาน',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ProfileScreen(state: state)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(Brand.disclaimer, style: t.bodySmall, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _buildAlgorithmicDiagnosisCard(BuildContext context, AppState state) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final range = state.progress.readinessRange(minAnswered: 5);
    final allClusters = state.progress.clusters().where((e) => e.cluster.examWeight > 0).toList()
      ..sort((a, b) => a.mean.compareTo(b.mean));
    final visible = _showAllClusters ? allClusters : state.progress.focus(n: 4);

    return PrepCard(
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
                Text('ประเมินความพร้อม & จุดอ่อน', style: t.titleSmall),
                const StatusPill('ประมวลผลอัตโนมัติ', tone: Tone.action),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'วิเคราะห์ความแม่นยำรายบทเทียบน้ำหนักข้อสอบ ก.พ. จริง',
            style: t.bodySmall,
          ),
          const SizedBox(height: 12),
          OcscRadarChart(state: state),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: k.surface,
              border: Border.all(color: k.line),
              borderRadius: BorderRadius.circular(k.rMd),
            ),
            child: Row(
              children: [
                Icon(Icons.menu_book_rounded, color: k.action, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ตำราดิจิทัล (Webbook)', style: t.titleSmall),
                      Text(
                        state.webbookCompletedChapters > 0
                            ? 'อ่านแล้ว ${state.webbookCompletedChapters}/${WebbookLinks.totalChapters} บท • ครบ 3 เล่ม ก.พ. 2570'
                            : 'อ่านบทเรียนเต็ม 21 บท + ตัวอย่างข้อสอบทีละขั้น',
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => WebbookLinks.open(WebbookLinks.baseUrl),
                  child: const Text('เปิดตำรา →'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.ground,
              borderRadius: BorderRadius.circular(k.rMd),
              border: Border.all(color: k.line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ความพร้อมสอบคาดการณ์', style: t.labelMedium),
                      const SizedBox(height: 2),
                      Text(
                        range == null
                            ? 'ทำเพิ่มอีก ${(5 - state.progress.latest.length).clamp(1, 5)} ข้อ เพื่อคำนวณช่วงความเชื่อมั่น'
                            : 'ประมาณ ${(range.$2 * 100).round()}% (ช่วงความเชื่อมั่น ${(range.$1 * 100).round()}% – ${(range.$3 * 100).round()}%)',
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  range == null ? 'รอข้อมูล' : '${(range.$2 * 100).round()}%',
                  tone: range == null
                      ? Tone.neutral
                      : (range.$2 >= 0.60 ? Tone.pass : Tone.flag),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _showAllClusters ? 'อันดับความแม่นยำทั้ง ${allClusters.length} กลุ่มวิชา' : 'จุดอ่อนเร่งด่วนที่อัลกอริทึมจัดลำดับให้ซ่อมก่อน',
            style: t.labelMedium?.copyWith(color: k.inkMuted),
          ),
          const SizedBox(height: 8),
          for (final e in visible) ...[
            Builder(builder: (_) {
              final st = state.progress.status(e);
              final (stLabel, stTone) = switch (st) {
                ClusterStatus.strong => ('แข็งแกร่ง', Tone.pass),
                ClusterStatus.weak => ('จุดอ่อน', Tone.miss),
                ClusterStatus.building => ('กำลังสร้างฐาน', Tone.flag),
                ClusterStatus.notEnough => ('รอข้อมูล (${e.seen} ข้อ)', Tone.neutral),
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: k.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: k.line),
                  ),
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
                                Text(e.cluster.label, style: t.titleSmall?.copyWith(fontSize: 13.5)),
                                StatusPill(stLabel, tone: stTone),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'ค่าประเมิน ${(e.mean * 100).round()}% (ช่วง ${(e.low * 100).round()}–${(e.high * 100).round()}%) • น้ำหนัก ${(e.cluster.examWeight * 100).round()}%',
                              style: t.bodySmall?.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          if (!state.startDrill(cluster: e.cluster.id)) {
                            showPaywallSheet(context, state: state);
                          }
                        },
                        child: const Text('ซ่อมจุดนี้ →'),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _showAllClusters = !_showAllClusters),
              child: Text(_showAllClusters ? 'แสดงเฉพาะ 4 จุดเร่งด่วน' : 'ดูครบทั้ง ${allClusters.length} กลุ่มวิชา ▾'),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => showExamDiagnosisSheet(
                context,
                state: state,
                report: ExamDiagnosisNarrator.forOverall(state: state),
              ),
              icon: const Icon(Icons.auto_stories_rounded, size: 18),
              label: const Text('กดอ่านรายงานวินิจฉัยภาพรวมฉบับเต็ม →'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SteamBadgeRow extends StatelessWidget {
  const _SteamBadgeRow({required this.item, required this.onTap});
  final AchievementProgress item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final b = item.badge;
    final unlocked = item.unlocked;
    final isRare = b.isRare;
    final rareColor = b.rarityTier == AchievementRarityTier.ultraRare
        ? const Color(0xFFF59E0B)
        : const Color(0xFFD97706);

    return Opacity(
      opacity: unlocked ? 1.0 : 0.78,
      child: Material(
        color: unlocked ? k.surface : k.ground,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              // Steam-style horizontal global unlock fill bar along bottom/background
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: (b.rarityPercent / 100).clamp(0.04, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: (isRare ? rareColor : k.action).withValues(alpha: unlocked ? 0.07 : 0.045),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: unlocked && isRare
                        ? rareColor.withValues(alpha: 0.78)
                        : unlocked
                            ? k.pass.withValues(alpha: 0.48)
                            : k.line,
                    width: unlocked && isRare ? 1.5 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: unlocked && isRare
                            ? [BoxShadow(color: rareColor.withValues(alpha: 0.35), blurRadius: 10)]
                            : null,
                      ),
                      child: BoldGeometricBadge(badgeId: b.id, unlocked: unlocked, size: 48),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(b.title, style: t.titleSmall?.copyWith(fontSize: 13.5)),
                              StatusPill(b.tag, tone: isRare ? Tone.flag : Tone.action),
                              if (unlocked) const StatusPill('ปลดล็อกแล้ว', tone: Tone.pass),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(b.description, style: t.bodySmall),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: item.fraction,
                                    minHeight: 5,
                                    backgroundColor: k.sunken,
                                    color: unlocked ? k.pass : k.action,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${item.clamped}/${b.max}',
                                style: t.labelSmall?.copyWith(color: k.inkMuted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: isRare ? k.flagTint : k.sunken,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isRare ? rareColor.withValues(alpha: 0.45) : k.line,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            b.rarity,
                            style: t.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: isRare ? rareColor : k.ink,
                            ),
                          ),
                          Text(
                            isRare ? 'หายาก' : 'ของผู้สอบ',
                            style: t.bodySmall?.copyWith(
                              fontSize: 9.5,
                              color: isRare ? rareColor : k.inkMuted,
                            ),
                          ),
                        ],
                      ),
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
}
