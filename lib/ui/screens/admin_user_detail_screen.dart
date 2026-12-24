import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';
import '../../state/webbook_links.dart';

/// Detailed per-user exam & learning activity inspector inside the Admin Console.
class AdminUserDetailScreen extends StatefulWidget {
  const AdminUserDetailScreen({
    super.key,
    required this.state,
    required this.user,
  });

  final AppState state;
  final AdminUserRecord user;

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  static final RegExp _wsRe = RegExp(r'\s+');

  AdminUserDetail? _detail;
  bool _loading = true;
  String? _error;

  // Cached lookup maps & derived stats so scrolling never recomputes RegExp/dates/aggregates.
  late final Map<String, Item> _itemById;
  final Map<String, String> _dateCache = {};
  Map<String, (int correct, int total, int secs, int timed)> _catStats = const {};
  List<MapEntry<String, (int correct, int total)>> _sortedClusters = const [];
  List<String> _attemptPreviews = const [];
  List<MapEntry<String, int>> _sortedBehaviorCounts = const [];
  List<MapEntry<String, int>> _sortedErrorTags = const [];
  int _examSecsSum = 0;
  int _examAnsSum = 0;

  @override
  void initState() {
    super.initState();
    _itemById = {for (final i in widget.state.content.items) i.id: i};
    _load();
  }

  void _recomputeDerived(AdminUserDetail detail) {
    _dateCache.clear();
    final catStats = <String, (int correct, int total, int secs, int timed)>{};
    final clusterStats = <String, (int correct, int total)>{};
    for (final a in detail.allAttemptsCompact) {
      final item = _itemById[a.itemId];
      final cat = item?.category ?? 'อื่นๆ';
      final prev = catStats[cat] ?? (0, 0, 0, 0);
      final validSec = a.seconds != null && a.seconds! >= 0 && a.seconds! < 3600;
      catStats[cat] = (
        prev.$1 + (a.correct ? 1 : 0),
        prev.$2 + 1,
        prev.$3 + (validSec ? a.seconds! : 0),
        prev.$4 + (validSec ? 1 : 0),
      );

      final cl = item?.cluster;
      if (cl != null && cl.isNotEmpty) {
        final prevCl = clusterStats[cl] ?? (0, 0);
        clusterStats[cl] = (prevCl.$1 + (a.correct ? 1 : 0), prevCl.$2 + 1);
      }
    }
    _catStats = catStats;
    _sortedClusters = clusterStats.entries.toList()
      ..sort((a, b) => (a.value.$1 / a.value.$2).compareTo(b.value.$1 / b.value.$2));

    _attemptPreviews = List<String>.generate(detail.recentAttempts.length, (i) {
      final a = detail.recentAttempts[i];
      final stem = _itemById[a.itemId]?.stem.replaceAll(_wsRe, ' ').trim() ?? '';
      if (stem.isEmpty) return a.itemId;
      return stem.length > 78 ? '${stem.substring(0, 78)}…' : stem;
    }, growable: false);

    _sortedBehaviorCounts = detail.behavior.eventCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _sortedErrorTags = detail.behavior.errorTags.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _examSecsSum = detail.results.fold<int>(0, (acc, r) => acc + r.elapsedSeconds);
    _examAnsSum = detail.results.fold<int>(0, (acc, r) => acc + (r.answered > 0 ? r.answered : r.total));
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await widget.state.fetchAdminUserDetail(widget.user.uid);
      if (!mounted) return;
      _recomputeDerived(d);
      setState(() {
        _detail = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _formatDate(String raw, {bool withTime = false}) {
    if (raw.isEmpty) return '-';
    final key = withTime ? 't:$raw' : 'd:$raw';
    final cached = _dateCache[key];
    if (cached != null) return cached;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return _dateCache[key] = raw;
    final th = parsed.toUtc().add(const Duration(hours: 7));
    final d = th.day.toString().padLeft(2, '0');
    final m = th.month.toString().padLeft(2, '0');
    final beYear = th.year + 543;
    if (!withTime) return _dateCache[key] = '$d/$m/$beYear';
    final hh = th.hour.toString().padLeft(2, '0');
    final mm = th.minute.toString().padLeft(2, '0');
    return _dateCache[key] = '$d/$m/$beYear $hh:$mm น.';
  }

  String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '-';
    if (totalSeconds < 60) return '$totalSeconds วิ';
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    if (mins < 60) return secs == 0 ? '$mins นาที' : '$mins:${secs.toString().padLeft(2, '0')} น.';
    final hrs = mins ~/ 60;
    final remMins = mins % 60;
    return '$hrs ชม. $remMins นาที';
  }

  String _confLabel(String? raw) => switch (raw) {
        'guess' => 'เดา',
        'unsure' => 'ลังเล',
        'sure' => 'มั่นใจ',
        _ => '-',
      };

  String _eventLabel(String event) => switch (event) {
        'auth_guest_started' => 'เริ่มใช้งานแบบ Guest',
        'auth_signed_in' => 'เข้าสู่ระบบ',
        'diagnostic_started' => 'เริ่มวัดระดับ 10 ข้อ',
        'diagnostic_completed' => 'จบวัดระดับ 10 ข้อ',
        'mock_exam_started' => 'เริ่มสอบจำลอง (Mock)',
        'mock_exam_finished' => 'ส่งข้อสอบจำลอง (Mock)',
        'drill_finished' => 'จบชุดตะลุยฝึก (Drill)',
        'fluency_drill_started' => 'เริ่มชุดแก้กับดักเวลา',
        'law_consulted' => 'เปิดดูคู่มือ/กฎหมาย',
        'paywall_viewed' => 'เปิดหน้าแพ็กเกจ (Paywall)',
        'checkout_started' => 'กดเริ่มชำระเงิน Stripe',
        'apple_iap_purchased' => 'ซื้อผ่าน App Store',
        'apple_iap_restored' => 'กู้คืนสิทธิ์ App Store',
        'free_drill_quota_blocked' => 'ติดโควต้าฝึกฟรีรายวัน',
        'free_mock_quota_blocked' => 'ติดโควต้า Mock ฟรี',
        'error_report_submitted' => 'ส่งรายงานปัญหา/ข้อสอบผิด',
        'guarantee_claim_submitted' => 'ยื่นคำขอรับประกันสอบผ่าน',
        'profile_photo_updated' => 'เปลี่ยนรูปโปรไฟล์',
        _ => event,
      };

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final detail = _detail;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: k.ground,
        appBar: AppBar(
          title: Text(widget.user.displayLabel),
          backgroundColor: k.surface,
          surfaceTintColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: 'รีเฟรชข้อมูลผู้สอบ',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              const Tab(text: 'สรุป & หมวดวิชา'),
              Tab(text: 'ผลสอบ (${detail?.results.length ?? 0})'),
              Tab(text: 'รายข้อ (${detail?.recentAttempts.length ?? 0})'),
              Tab(text: 'พฤติกรรม (${detail?.behavior.recentEvents.length ?? 0})'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline_rounded, size: 38, color: k.miss),
                          const SizedBox(height: 10),
                          Text(_error!, textAlign: TextAlign.center, style: t.bodyMedium),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: _load, child: const Text('ลองโหลดใหม่')),
                        ],
                      ),
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: TabBarView(
                        children: [
                          _buildSummaryTab(context, detail!),
                          _buildResultsTab(context, detail),
                          _buildAttemptsTab(context, detail),
                          _buildBehaviorTab(context, detail),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }

  Widget _buildSummaryTab(
    BuildContext context,
    AdminUserDetail detail,
  ) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final p = detail.profile;
    final s = detail.summary;
    final prefs = detail.prefs;
    final trackLabel = prefs.track == 'master' ? 'ป.โท (65/50/60)' : 'ป.ตรี (60/50/60)';
    final gates = prefs.track == 'master'
        ? const {'A1': 65, 'A2': 50, 'A3': 60}
        : const {'A1': 60, 'A2': 50, 'A3': 60};
    final catStats = _catStats;
    final sortedClusters = _sortedClusters;

    Widget kpiBox(String label, String value, {String? sub, Color? accent}) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: k.surface,
              border: Border.all(color: k.line),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.labelSmall?.copyWith(color: k.inkMuted)),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: t.titleLarge?.copyWith(
                    color: accent ?? k.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (sub != null) Text(sub, style: t.labelSmall?.copyWith(color: k.inkMuted)),
              ],
            ),
          ),
        );

    final double? displayAvg = s.timedCount > 0
        ? s.avgSeconds
        : (_examAnsSum > 0 && _examSecsSum > 0 ? _examSecsSum / _examAnsSum : null);
    final int displayTotal = s.totalSeconds > 0 ? s.totalSeconds : _examSecsSum;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: k.surface,
                    border: Border.all(color: k.line),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(p.displayLabel, style: t.titleMedium),
                          if (p.isAnonymous) const StatusPill('Guest', tone: Tone.neutral),
                          if (p.isAdmin) const StatusPill('Admin', tone: Tone.action),
                          StatusPill(p.tierLabel, tone: p.entitlementActive ? Tone.pass : Tone.neutral),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (p.email.isNotEmpty) p.email,
                          'UID: ${p.uid}',
                        ].join(' • '),
                        style: t.labelSmall?.copyWith(color: k.inkMuted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'สร้างบัญชี: ${_formatDate(p.createdAt, withTime: true)} • เข้าล่าสุด: ${_formatDate(p.lastSignInAt, withTime: true)}',
                        style: t.labelSmall?.copyWith(color: k.inkMuted),
                      ),
                      if (p.entitlementActive && p.expiresAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'สิทธิ์หมดอายุ: ${_formatDate(p.expiresAt!, withTime: true)}${p.source != null ? ' • ช่องทาง: ${p.source}' : ''}',
                          style: t.labelSmall?.copyWith(color: k.pass),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // KPI Strip
                Row(
                  children: [
                    kpiBox('ทำทั้งหมด', '${s.totalAttempts} ข้อ', sub: 'Drill ${s.drillAttempts} • Exam ${s.examAttempts}'),
                    const SizedBox(width: 8),
                    kpiBox('ความแม่นยำรวม', '${s.accuracyPct}%', sub: 'ถูก ${s.correctAttempts}/${s.totalAttempts}'),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    kpiBox(
                      'ความเร็วเฉลี่ย',
                      displayAvg != null ? '${displayAvg.toStringAsFixed(0)} วิ/ข้อ' : '-',
                      sub: displayTotal > 0
                          ? 'เวลารวม ${_formatDuration(displayTotal)}'
                          : 'ยังไม่มีข้อมูลเวลา (อัปเดตตัวจับเวลาแล้ว)',
                    ),
                    const SizedBox(width: 8),
                    kpiBox(
                      'มั่นใจแต่พลาด',
                      '${s.hypercorrectionCount}',
                      sub: 'เดาถูก ${s.luckyGuessCount} • สอบจำลอง ${detail.results.length} ชุด',
                      accent: s.hypercorrectionCount > 0 ? k.miss : k.ink,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Per-Category Multi-Gate Breakdown
                Text('แยกคะแนน 3 หมวดวิชา (สาย $trackLabel)', style: t.titleSmall),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: k.surface,
                    border: Border.all(color: k.line),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < const ['A1', 'A2', 'A3'].length; i++) ...[
                        if (i > 0) Divider(height: 1, color: k.line),
                        Builder(builder: (_) {
                          final cat = const ['A1', 'A2', 'A3'][i];
                          final label = widget.state.content.taxonomy.categories[cat] ?? cat;
                          final st = catStats[cat] ?? (0, 0, 0, 0);
                          final pct = st.$2 == 0 ? 0 : ((st.$1 / st.$2) * 100).round();
                          final gate = gates[cat] ?? 60;
                          final avgSec = st.$4 == 0 ? '-' : '${(st.$3 / st.$4).round()} วิ/ข้อ';
                          final passed = st.$2 > 0 && pct >= gate;
                          return ListTile(
                            dense: true,
                            title: Text(label, style: t.titleSmall),
                            subtitle: Text(
                              st.$2 == 0
                                  ? 'ยังไม่เคยฝึกหมวดนี้'
                                  : 'ถูก ${st.$1}/${st.$2} ข้อ • เฉลี่ย $avgSec • เกณฑ์ $gate%',
                              style: t.labelSmall?.copyWith(color: k.inkMuted),
                            ),
                            trailing: st.$2 == 0
                                ? const StatusPill('-', tone: Tone.neutral)
                                : StatusPill('$pct%', tone: passed ? Tone.pass : Tone.miss),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
                if (sortedClusters.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('ความแม่นยำรายหัวข้อ (เรียงจากจุดอ่อนสุด)', style: t.titleSmall),
                ],
              ],
            ),
          ),
        ),
        if (sortedClusters.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList.builder(
              itemCount: sortedClusters.length,
              itemBuilder: (ctx, i) {
                final e = sortedClusters[i];
                final isFirst = i == 0;
                final isLast = i == sortedClusters.length - 1;
                final name = widget.state.content.taxonomy.clusters[e.key]?.label ?? e.key;
                final pct = ((e.value.$1 / e.value.$2) * 100).round();
                return RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: k.surface,
                      border: Border(
                        left: BorderSide(color: k.line),
                        right: BorderSide(color: k.line),
                        top: isFirst ? BorderSide(color: k.line) : BorderSide.none,
                        bottom: BorderSide(color: k.line),
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: isFirst ? const Radius.circular(4) : Radius.zero,
                        bottom: isLast ? const Radius.circular(4) : Radius.zero,
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(name, style: t.bodyMedium),
                      subtitle: Text('ถูก ${e.value.$1}/${e.value.$2} ข้อ', style: t.labelSmall?.copyWith(color: k.inkMuted)),
                      trailing: StatusPill('$pct%', tone: pct >= 60 ? Tone.pass : Tone.miss),
                    ),
                  ),
                );
              },
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('พฤติกรรมการเรียน & เป้าหมาย', style: t.titleSmall),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: k.surface,
                    border: Border.all(color: k.line),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ตำแหน่งที่เล็ง: ${prefs.role.isNotEmpty ? prefs.role : '-'} • เป้าหมาย: ${prefs.dailyGoal > 0 ? '${prefs.dailyGoal} ข้อ/วัน' : '-'} • Combo สูงสุด: x${prefs.bestStreak}', style: t.bodySmall),
                      const SizedBox(height: 4),
                      Text('ความมั่นใจที่บันทึก: เดา ${s.guessCount} • ลังเล ${s.unsureCount} • มั่นใจ ${s.sureCount}', style: t.bodySmall),
                      const SizedBox(height: 4),
                      Text('Flashcard SM-2: เริ่มทวน ${s.srsCardsStarted} ใบ • จำได้ ${s.srsCardsRecalled} ใบ • ทวนสะสม ${prefs.srsReviews} ครั้ง', style: t.bodySmall),
                      const SizedBox(height: 4),
                      Text('ตำรา Webbook: อ่านจบ ${s.webbookCompletedSlugs.length}/${WebbookLinks.totalChapters} บท • เปิดดูคู่มือกฎหมาย ${prefs.lawConsults} ครั้ง • เหรียญ ${s.unlockedBadges}', style: t.bodySmall),
                      if (s.webbookCompletedSlugs.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('บทที่อ่านจบ: ${s.webbookCompletedSlugs.join(', ')}', style: t.labelSmall?.copyWith(color: k.inkMuted)),
                      ],
                    ],
                  ),
                ),
                if (detail.claims.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('คำขอเคลมรับประกัน (${detail.claims.length})', style: t.titleSmall),
                  const SizedBox(height: 8),
                  for (final c in detail.claims) ...[
                    PrepCard(
                      elevated: false,
                      child: Text(
                        '${c.examSitting} • ${c.status} • ${c.attemptsAtClaim} ข้อ / ${c.mocksAtClaim} Mock • ${_formatDate(c.createdAt, withTime: true)}',
                        style: t.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultsTab(BuildContext context, AdminUserDetail detail) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    if (detail.results.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PrepCard(
            elevated: false,
            child: Text('ผู้ใช้นี้ยังไม่มีประวัติการสอบ Mock หรือวัดระดับ 10 ข้อ', style: t.bodyMedium),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: detail.results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final r = detail.results[i];
        final passed = r.passedAllGates(detail.prefs.track);
        final avgSec = r.avgSecondsPerAnswered;
        final pattern = r.pacingPatternLabel;
        return RepaintBoundary(
          child: PrepCard(
            elevated: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusPill(r.isDiagnostic ? 'วัดระดับ' : 'Mock Exam', tone: Tone.action),
                    StatusPill('${r.correct}/${r.total} (${r.percent}%)', tone: passed ? Tone.pass : Tone.miss),
                    StatusPill(passed ? 'ผ่านครบ 3 ด่าน' : 'ยังไม่ผ่าน', tone: passed ? Tone.pass : Tone.flag),
                    if (pattern != null) StatusPill(pattern, tone: Tone.neutral),
                  ],
                ),
                const SizedBox(height: 8),
                Text(r.title, style: t.titleSmall),
                const SizedBox(height: 4),
                Text(
                  [
                    'เสร็จเมื่อ ${_formatDate(r.finishedAt, withTime: true)}',
                    'เวลารวม ${_formatDuration(r.elapsedSeconds)}',
                    if (avgSec != null) 'เฉลี่ย ${avgSec.toStringAsFixed(0)} วิ/ข้อ',
                    'ตอบ ${r.answered}/${r.total}',
                    if (r.slow != null && r.slow! > 0) 'ช้า ${r.slow} ข้อ${r.slowRight != null ? ' (ถูก ${r.slowRight})' : ''}',
                    if (r.lookups != null && r.lookups! > 0) 'เปิดดูตัวบท ${r.lookups} ครั้ง${r.lookedUp != null ? ' (${r.lookedUp} ข้อ)' : ''}',
                  ].join(' • '),
                  style: t.labelSmall?.copyWith(color: k.inkMuted),
                ),
                if (r.byCategory.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final cat in const ['A1', 'A2', 'A3'])
                        if (r.byCategory[cat] case (final int c, final int tot))
                          if (tot > 0)
                            StatusPill(
                              '$cat: $c/$tot (${((c / tot) * 100).round()}%)',
                              tone: Tone.neutral,
                            ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAttemptsTab(
    BuildContext context,
    AdminUserDetail detail,
  ) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    if (detail.recentAttempts.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PrepCard(
            elevated: false,
            child: Text('ผู้ใช้นี้ยังไม่มีประวัติการทำข้อสอบ', style: t.bodyMedium),
          ),
        ],
      );
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Text(
              'แสดง 100 ข้อล่าสุด (จากทั้งหมด ${detail.summary.totalAttempts} ข้อ)',
              style: t.labelSmall?.copyWith(color: k.inkMuted),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverList.builder(
            itemCount: detail.recentAttempts.length,
            itemBuilder: (ctx, i) {
              final a = detail.recentAttempts[i];
              final isFirst = i == 0;
              final isLast = i == detail.recentAttempts.length - 1;
              final cat = _itemById[a.itemId]?.category ?? '-';
              final preview = _attemptPreviews[i];
              return RepaintBoundary(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: k.surface,
                    border: Border(
                      left: BorderSide(color: k.line),
                      right: BorderSide(color: k.line),
                      top: isFirst ? BorderSide(color: k.line) : BorderSide.none,
                      bottom: BorderSide(color: k.line),
                    ),
                    borderRadius: BorderRadius.vertical(
                      top: isFirst ? const Radius.circular(4) : Radius.zero,
                      bottom: isLast ? const Radius.circular(4) : Radius.zero,
                    ),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      a.correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                      color: a.correct ? k.pass : k.miss,
                      size: 20,
                    ),
                    title: Text(
                      preview,
                      style: t.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: k.ink),
                    ),
                    subtitle: Text(
                      [
                        '$cat (${a.itemId})',
                        'ตอบ ${a.letter}',
                        a.mode == 'exam' ? 'Exam' : 'Drill',
                        if (a.confidence != null) 'มั่นใจ: ${_confLabel(a.confidence)}',
                        if (a.seconds != null) '${a.seconds} วิ',
                        _formatDate(a.at, withTime: true),
                      ].join(' • '),
                      style: t.labelSmall?.copyWith(color: k.inkMuted),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBehaviorTab(BuildContext context, AdminUserDetail detail) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final b = detail.behavior;
    final sortedCounts = _sortedBehaviorCounts;
    final sortedTags = _sortedErrorTags;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: k.surface,
                    border: Border.all(color: k.line),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'ใช้งานครั้งแรก: ${_formatDate(b.firstSeenAt, withTime: true)} • กิจกรรมล่าสุด: ${_formatDate(b.lastEventAt, withTime: true)}',
                    style: t.bodySmall,
                  ),
                ),
                const SizedBox(height: 14),
                Text('สรุปพฤติกรรมสะสม (Funnel Events)', style: t.titleSmall),
              ],
            ),
          ),
        ),
        if (sortedCounts.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: PrepCard(
                elevated: false,
                child: Text('ยังไม่มีบันทึกพฤติกรรมใน telemetry', style: t.bodyMedium),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: sortedCounts.length,
              itemBuilder: (ctx, i) {
                final e = sortedCounts[i];
                final isFirst = i == 0;
                final isLast = i == sortedCounts.length - 1;
                return RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: k.surface,
                      border: Border(
                        left: BorderSide(color: k.line),
                        right: BorderSide(color: k.line),
                        top: isFirst ? BorderSide(color: k.line) : BorderSide.none,
                        bottom: BorderSide(color: k.line),
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: isFirst ? const Radius.circular(4) : Radius.zero,
                        bottom: isLast ? const Radius.circular(4) : Radius.zero,
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(_eventLabel(e.key), style: t.bodyMedium),
                      subtitle: Text(e.key, style: t.labelSmall?.copyWith(color: k.inkMuted)),
                      trailing: StatusPill('${e.value} ครั้ง', tone: Tone.neutral),
                    ),
                  ),
                );
              },
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (sortedTags.isNotEmpty) ...[
                  Text('แท็กสาเหตุที่ผู้ใช้ระบุเอง (Error Tags)', style: t.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final e in sortedTags) StatusPill('${e.key}: ${e.value}', tone: Tone.flag),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                Text('ไทม์ไลน์ 30 กิจกรรมล่าสุด', style: t.titleSmall),
              ],
            ),
          ),
        ),
        if (b.recentEvents.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverToBoxAdapter(
              child: PrepCard(
                elevated: false,
                child: Text('ยังไม่มีไทม์ไลน์กิจกรรมล่าสุด', style: t.bodyMedium),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList.builder(
              itemCount: b.recentEvents.length,
              itemBuilder: (ctx, i) {
                final ev = b.recentEvents[i];
                final isFirst = i == 0;
                final isLast = i == b.recentEvents.length - 1;
                return RepaintBoundary(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: k.surface,
                      border: Border(
                        left: BorderSide(color: k.line),
                        right: BorderSide(color: k.line),
                        top: isFirst ? BorderSide(color: k.line) : BorderSide.none,
                        bottom: BorderSide(color: k.line),
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: isFirst ? const Radius.circular(4) : Radius.zero,
                        bottom: isLast ? const Radius.circular(4) : Radius.zero,
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(_eventLabel(ev.event), style: t.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        [
                          _formatDate(ev.at, withTime: true),
                          if (ev.params.isNotEmpty)
                            ev.params.entries.map((e) => '${e.key}=${e.value}').join(', '),
                        ].join(' • '),
                        style: t.labelSmall?.copyWith(color: k.inkMuted),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
