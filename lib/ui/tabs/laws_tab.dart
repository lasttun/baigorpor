import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';
import '../../state/exam_encyclopedia_data.dart';
import '../../state/webbook_links.dart';
import '../widgets/report_issue_sheet.dart';
import '../widgets/sheets.dart';

/// Exam Encyclopedia & Study Guide tab ("ทริค & คู่มือ ก.พ.") combining
/// interactive topic cards, exam strategy, common traps, Law Watch, and full references.
class LawsTab extends StatefulWidget {
  const LawsTab({super.key, required this.state});
  final AppState state;

  @override
  State<LawsTab> createState() => _LawsTabState();
}

class _LawsTabState extends State<LawsTab> {
  String _selectedFilter = 'all'; // all, strategy, A1, A2, A3, traps, refs
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _refGroupOf(String id) {
    if (id.startsWith('ACT_') || id.startsWith('CRIMINAL_')) return 'กฎหมาย ก.พ.';
    if (id.startsWith('ENG_')) return 'ภาษาอังกฤษ';
    return 'คิดวิเคราะห์ & สูตรลัด';
  }

  (Color accent, Color tint) _styleForCategory(PrepTokens k, EncyclopediaCategory cat) => switch (cat) {
        EncyclopediaCategory.strategy => (k.stamp, k.stampTint),
        EncyclopediaCategory.a1 => (k.action, k.actionTint),
        EncyclopediaCategory.a2 => (k.flag, k.flagTint),
        EncyclopediaCategory.a3 => (k.pass, k.passTint),
      };

  Future<void> _openEncyclopediaReader(BuildContext context, EncyclopediaEntry entry) async {
    final s = widget.state;
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final (accent, tint) = _styleForCategory(k, entry.category);
    final linkedRef = entry.refId == null ? null : s.content.references[entry.refId];
    s.recordLawConsult();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: k.ground,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.88, maxWidth: 720),
        child: Column(
          children: [
            // Sticky Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(bottom: BorderSide(color: k.line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 5,
                      decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
                        child: Icon(entry.icon, color: accent, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                StatusPill(
                                  entry.category.label,
                                  tone: switch (entry.category) {
                                    EncyclopediaCategory.strategy => Tone.stamp,
                                    EncyclopediaCategory.a1 => Tone.action,
                                    EncyclopediaCategory.a2 => Tone.flag,
                                    EncyclopediaCategory.a3 => Tone.pass,
                                  },
                                ),
                                if (entry.examWeightBadge != null)
                                  StatusPill(entry.examWeightBadge!, tone: Tone.neutral),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(entry.title, style: t.titleMedium),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'ปิด',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Scrollable Editorial Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrepCard(
                      child: Text(entry.overview, style: t.bodyMedium?.copyWith(height: 1.6)),
                    ),
                    const SizedBox(height: 12),
                    PrepCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('แก่นสำคัญที่ต้องจำให้แม่น', style: t.titleSmall?.copyWith(color: accent)),
                          const SizedBox(height: 10),
                          for (var i = 0; i < entry.mustKnowPoints.length; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.check_circle_rounded, size: 17, color: accent),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(entry.mustKnowPoints[i], style: t.bodyMedium?.copyWith(height: 1.5)),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: k.actionTint,
                        borderRadius: BorderRadius.circular(k.rLg),
                        border: Border(left: BorderSide(color: k.action, width: 4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.bolt_rounded, color: k.action, size: 18),
                              const SizedBox(width: 6),
                              Text('ทริคทำข้อสอบให้ไวและแม่น', style: t.titleSmall?.copyWith(color: k.action)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(entry.examTrick, style: t.bodyMedium?.copyWith(height: 1.55)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: k.flagTint,
                        borderRadius: BorderRadius.circular(k.rLg),
                        border: Border.all(color: k.flag.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.warning_amber_rounded, color: k.flag, size: 19),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('ข้อควรระวัง (อย่าพลาดจุดนี้)', style: t.labelLarge?.copyWith(color: k.flag)),
                                const SizedBox(height: 2),
                                Text(entry.warningNote, style: t.bodySmall?.copyWith(height: 1.5, color: k.ink)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (linkedRef != null) ...[
                      const SizedBox(height: 12),
                      PrepCard(
                        color: k.surface,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('ตัวบท / สูตรอ้างอิง: ${linkedRef.title}', style: t.titleSmall),
                            const SizedBox(height: 8),
                            for (final p in linkedRef.paragraphs) ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text('${p.$1} ${p.$2}', style: t.bodySmall?.copyWith(height: 1.5)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Bottom Action Bar
            Container(
              decoration: BoxDecoration(
                color: k.surface,
                border: Border(top: BorderSide(color: k.line)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'เปิดอ่านบทเต็มในตำรา (Webbook)',
                        onPressed: () {
                          final link = WebbookLinks.forEncyclopedia(
                            entry.id,
                            clusterId: entry.clusterId,
                            categoryId: entry.category == EncyclopediaCategory.strategy ? null : entry.category.id,
                          );
                          WebbookLinks.open(link.url);
                        },
                        icon: Icon(Icons.menu_book_rounded, color: k.action),
                        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      ),
                      IconButton(
                        tooltip: 'แจ้งเนื้อหา/กฎหมายอัปเดต',
                        onPressed: () {
                          Navigator.pop(ctx);
                          showErrorReportSheet(
                            context,
                            s,
                            initialCategory: ErrorReportCategory.lawOutdated,
                            itemId: entry.id,
                            itemLabel: entry.title,
                            screenContext: 'laws_encyclopedia',
                          );
                        },
                        icon: Icon(Icons.report_problem_outlined, color: k.inkMuted),
                        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            final started = entry.clusterId != null
                                ? s.startDrill(category: entry.category.id, cluster: entry.clusterId)
                                : entry.category != EncyclopediaCategory.strategy
                                    ? s.startDrill(category: entry.category.id)
                                    : s.startConfiguredDrill();
                            if (!started) showPaywallSheet(context, state: s);
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(
                            entry.clusterId != null
                                ? 'ฝึกเรื่องนี้ (${s.drillCountLimit} ข้อ) →'
                                : 'ลุยฝึกข้อสอบ (${s.drillCountLimit} ข้อ) →',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openTrapReader(BuildContext context, ErrorPattern pat, int hitCount) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: k.surface,
        title: Row(
          children: [
            Icon(Icons.report_problem_rounded, color: k.miss, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text(pat.label, style: t.titleMedium)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hitCount > 0) ...[
              StatusPill('คุณเคยหลงกลจุดนี้ $hitCount ข้อ', tone: Tone.miss),
              const SizedBox(height: 10),
            ],
            Text('ลักษณะการหลอกในข้อสอบ:', style: t.labelMedium?.copyWith(color: k.inkMuted)),
            const SizedBox(height: 4),
            Text(pat.description, style: t.bodyMedium?.copyWith(height: 1.5)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: k.passTint, borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.tips_and_updates_rounded, color: k.pass, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'วิธีแก้ให้หายขาด: ${pat.studyTip}',
                      style: t.bodySmall?.copyWith(color: k.ink, height: 1.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ปิด')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (!widget.state.startConfiguredDrill()) {
                showPaywallSheet(context, state: widget.state);
              }
            },
            child: Text('ลองฝึกกันพลาด (${widget.state.drillCountLimit} ข้อ)'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final alerts = s.content.alerts;
    final q = _query.trim().toLowerCase();

    const allEncyclopedia = ExamEncyclopediaCatalog.entries;
    final filteredEncyclopedia = allEncyclopedia.where((e) {
      final matchesFilter = switch (_selectedFilter) {
        'all' => true,
        'strategy' => e.category == EncyclopediaCategory.strategy,
        'A1' => e.category == EncyclopediaCategory.a1,
        'A2' => e.category == EncyclopediaCategory.a2,
        'A3' => e.category == EncyclopediaCategory.a3,
        _ => false,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return e.searchableText.contains(q);
    }).toList();

    final patternHitMap = <String, int>{
      for (final (pat, cnt) in s.progress.patternHits()) pat.id: cnt,
    };
    final allPatterns = s.content.taxonomy.patterns.values.toList();
    final showTraps = _selectedFilter == 'traps' || q.isNotEmpty;
    final filteredPatterns = !showTraps
        ? <ErrorPattern>[]
        : allPatterns.where((p) {
            if (q.isEmpty) return true;
            return '${p.label} ${p.description} ${p.studyTip}'.toLowerCase().contains(q);
          }).toList();

    final allRefs = s.content.references.entries.toList();
    final showRefs = _selectedFilter == 'refs' || q.isNotEmpty;
    final filteredRefs = !showRefs
        ? <MapEntry<String, RefSection>>[]
        : allRefs.where((e) {
            if (q.isEmpty) return true;
            final text = '${e.value.title} ${e.value.paragraphs.map((p) => p.$2).join(' ')}'.toLowerCase();
            return text.contains(q);
          }).toList();

    final filterChips = [
      ('all', 'สารานุกรม'),
      ('strategy', 'วางแผนสอบ'),
      ('A1', 'คิดวิเคราะห์'),
      ('A2', 'ภาษาอังกฤษ'),
      ('A3', 'กฎหมาย ก.พ.'),
      ('traps', 'กับดัก (${allPatterns.length})'),
      ('refs', 'ตัวบท & สูตร (${allRefs.length})'),
    ];

    const refGroups = ['กฎหมาย ก.พ.', 'คิดวิเคราะห์ & สูตรลัด', 'ภาษาอังกฤษ'];

    final strategyTiming = allEncyclopedia.firstWhere((e) => e.id == 'STRAT_TIMING_180');
    final strategyStructure = allEncyclopedia.firstWhere((e) => e.id == 'STRAT_STRUCTURE');

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Text('ทริค & คู่มือ ก.พ.', style: t.headlineMedium),
        const SizedBox(height: 2),
        Text(
          'สารานุกรมเตรียมสอบ ก.พ. ภาค ก. • จุดออกบ่อย • กับดัก & ตัวบทครบจบในที่เดียว',
          style: t.bodySmall?.copyWith(color: k.inkMuted),
        ),
        const SizedBox(height: 14),

        // Unified Encyclopedia Search Field
        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'ค้นหาทริค กฎหมาย มาตรา สูตรลัด หรือกับดัก...',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                    icon: const Icon(Icons.cancel_rounded, size: 18),
                  ),
            filled: true,
            fillColor: k.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: k.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: k.line),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Apple Newsroom-style Editorial Spotlight Card (clean, no heavy gradient)
        if (q.isEmpty && _selectedFilter == 'all') ...[
          PrepCard(
            color: k.surface,
            borderColor: k.action.withValues(alpha: 0.25),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const StatusPill('📚 สารานุกรมเตรียมสอบ ก.พ.', tone: Tone.action),
                    Text(
                      'เป้าหมาย ${s.currentTrack.label} • เหลือ ${s.targetDays} วัน',
                      style: t.bodySmall?.copyWith(color: k.inkMuted, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'รวมวิธีวางแผน สูตรลัด จุดออกซ้ำ และตัวบทสำคัญ',
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'กดเปิดอ่านทีละหัวข้อได้เลย อ่านทริคจบแล้วกดฝึกทำข้อสอบเรื่องนั้นต่อได้ทันที',
                  style: t.bodySmall?.copyWith(color: k.inkMuted, height: 1.45),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => _openEncyclopediaReader(context, strategyTiming),
                      icon: const Icon(Icons.timer_rounded, size: 17),
                      label: const Text('สูตรจัดเวลา 180 นาที'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openEncyclopediaReader(context, strategyStructure),
                      icon: const Icon(Icons.account_balance_rounded, size: 17),
                      label: const Text('เกณฑ์ผ่าน 3 ด่าน'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Filter Pills
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (id, label) in filterChips)
              ChoiceChip(
                label: Text(label, style: const TextStyle(fontSize: 12.5)),
                selected: _selectedFilter == id,
                onSelected: (_) => setState(() => _selectedFilter = id),
              ),
          ],
        ),
        const SizedBox(height: 14),

        if (filteredEncyclopedia.isEmpty && filteredPatterns.isEmpty && filteredRefs.isEmpty)
          PrepCard(
            child: Center(
              child: Text('ไม่พบหัวข้อที่ตรงกับ "$_query"', style: t.bodyMedium),
            ),
          ),

        // Section 1: Curated Encyclopedia Cards grouped cleanly
        if (filteredEncyclopedia.isNotEmpty) ...[
          for (final cat in EncyclopediaCategory.values) ...[
            Builder(builder: (_) {
              final catItems = filteredEncyclopedia.where((e) => e.category == cat).toList();
              if (catItems.isEmpty) return const SizedBox.shrink();
              final (accent, tint) = _styleForCategory(k, cat);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 2),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 16,
                          decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(99)),
                        ),
                        const SizedBox(width: 8),
                        Text('${cat.label} (${catItems.length} เรื่อง)', style: t.titleSmall),
                      ],
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 620 ? 2 : 1;
                      final cardWidth = cols == 1 ? c.maxWidth : (c.maxWidth - 10) / 2;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final entry in catItems)
                            SizedBox(
                              width: cardWidth,
                              child: Material(
                                color: k.surface,
                                borderRadius: BorderRadius.circular(k.rLg),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => _openEncyclopediaReader(context, entry),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(k.rLg),
                                      border: Border.all(color: k.line),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: tint,
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Icon(entry.icon, color: accent, size: 19),
                                            ),
                                            const Spacer(),
                                            if (entry.examWeightBadge != null)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: k.ground,
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                                child: Text(
                                                  entry.examWeightBadge!,
                                                  style: TextStyle(
                                                    color: k.inkMuted,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          entry.title,
                                          style: t.titleSmall?.copyWith(height: 1.3),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          entry.summary,
                                          style: t.bodySmall?.copyWith(color: k.inkMuted, height: 1.4),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: tint,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            entry.keyTag,
                                            style: TextStyle(
                                              color: accent,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              );
            }),
          ],
        ],

        // Compact Quick Links to Traps & Full Legal References when viewing Encyclopedia 'all'
        if (_selectedFilter == 'all' && q.isEmpty) ...[
          Material(
            color: k.surface,
            borderRadius: BorderRadius.circular(k.rLg),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: k.missTint,
                    child: Icon(Icons.report_problem_rounded, color: k.miss, size: 20),
                  ),
                  title: Text('รวม ${allPatterns.length} กับดักที่คนสอบตกซ้ำ'),
                  subtitle: const Text('วิธีสังเกตคำลวงและทริคแก้ให้หายขาด'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => setState(() => _selectedFilter = 'traps'),
                ),
                Divider(height: 1, color: k.line),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: k.passTint,
                    child: Icon(Icons.gavel_rounded, color: k.pass, size: 20),
                  ),
                  title: Text('คลังตัวบทกฎหมาย & สูตรฉบับเต็ม (${allRefs.length})'),
                  subtitle: const Text('เปิดอ่านรายมาตรา + ติดตามอัปเดตกฎหมายล่าสุด'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => setState(() => _selectedFilter = 'refs'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Section 2: Common Exam Traps Encyclopedia (9 Patterns from taxonomy)
        if (filteredPatterns.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(color: k.miss, borderRadius: BorderRadius.circular(99)),
                ),
                const SizedBox(width: 8),
                Text('รวมกับดักที่คนสอบตกซ้ำ (${filteredPatterns.length} จุด)', style: t.titleSmall),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 620 ? 2 : 1;
              final cardWidth = cols == 1 ? c.maxWidth : (c.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final pat in filteredPatterns)
                    Builder(builder: (_) {
                      final hits = patternHitMap[pat.id] ?? 0;
                      return SizedBox(
                        width: cardWidth,
                        child: Material(
                          color: k.surface,
                          borderRadius: BorderRadius.circular(k.rLg),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openTrapReader(context, pat, hits),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(k.rLg),
                                border: Border.all(color: hits > 0 ? k.miss.withValues(alpha: 0.45) : k.line),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.report_problem_rounded, color: k.miss, size: 18),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          pat.label,
                                          style: t.titleSmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (hits > 0) StatusPill('พลาด $hits ข้อ', tone: Tone.miss),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    pat.description,
                                    style: t.bodySmall?.copyWith(color: k.inkMuted, height: 1.4),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '💡 ทริคแก้: ${pat.studyTip}',
                                    style: t.labelSmall?.copyWith(color: k.pass, height: 1.35),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
        ],

        // Section 3: Law Watch & Searchable Reference / Full Sections
        if (filteredRefs.isNotEmpty) ...[
          if (alerts.isNotEmpty && q.isEmpty) ...[
            PrepCard(
              color: k.flagTint,
              borderColor: k.flag,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const StatusPill('อัปเดตกฎหมายล่าสุด', tone: Tone.flag, icon: Icons.notifications_active_outlined),
                      const SizedBox(width: 8),
                      Expanded(child: Text(alerts.first.title, style: t.titleSmall)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(alerts.first.summary, style: t.bodySmall?.copyWith(color: k.ink)),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(color: k.inkMuted, borderRadius: BorderRadius.circular(99)),
                ),
                const SizedBox(width: 8),
                Text('ตัวบท & สูตรฉบับเต็ม (${filteredRefs.length})', style: t.titleSmall),
              ],
            ),
          ),
          for (final group in refGroups) ...[
            Builder(builder: (_) {
              final items = filteredRefs.where((e) => _refGroupOf(e.key) == group).toList();
              if (items.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 6, top: 4),
                    child: Text(
                      '$group (${items.length})',
                      style: t.labelMedium?.copyWith(color: k.inkMuted),
                    ),
                  ),
                  Material(
                    color: k.surface,
                    borderRadius: BorderRadius.circular(k.rLg),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: k.line),
                          ListTile(
                            title: Text(items[i].value.title, style: t.titleSmall),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => showLawReaderSheet(context, items[i].value),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              );
            }),
          ],
        ],
      ],
    );
  }
}
