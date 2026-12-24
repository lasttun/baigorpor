import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';
import 'admin_user_detail_screen.dart';

/// Server-backed Admin Console for monitoring KPIs, managing users/entitlements,
/// triaging error reports, reviewing Pass-or-Extend Guarantee claims, and viewing logs.
class AdminInboxScreen extends StatefulWidget {
  const AdminInboxScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminInboxScreen> createState() => _AdminInboxScreenState();
}

class _AdminInboxScreenState extends State<AdminInboxScreen> {
  AdminDashboardSnapshot? _snapshot;
  bool _loading = true;
  bool _busyAction = false;
  String? _error;
  bool _onlyOpenReports = true;
  String _userSearch = '';
  String _userFilter = 'all'; // all, paid, admin, guest

  // Cached derived views so typing/scrolling never recomputes filters or date strings repeatedly.
  final Map<String, String> _dateCache = {};
  int _paidUserCount = 0;
  int _adminUserCount = 0;
  int _guestUserCount = 0;
  List<AdminUserRecord> _filteredUsers = const [];
  List<AdminErrorReport> _displayedReports = const [];
  List<AdminErrorReport> _recentOpenReports = const [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  void _recomputeCounts(AdminDashboardSnapshot snap) {
    var paid = 0;
    var admin = 0;
    var guest = 0;
    for (final u in snap.users) {
      if (u.entitlementActive) paid++;
      if (u.isAdmin) admin++;
      if (u.isAnonymous) guest++;
    }
    _paidUserCount = paid;
    _adminUserCount = admin;
    _guestUserCount = guest;
    _recentOpenReports = snap.reports.where((r) => !r.isResolved).take(3).toList(growable: false);
    _recomputeFilteredUsers(snap);
    _recomputeDisplayedReports(snap);
  }

  void _recomputeFilteredUsers(AdminDashboardSnapshot snap) {
    final query = _userSearch.trim().toLowerCase();
    _filteredUsers = snap.users.where((u) {
      final matchFilter = switch (_userFilter) {
        'paid' => u.entitlementActive,
        'admin' => u.isAdmin,
        'guest' => u.isAnonymous,
        _ => true,
      };
      if (!matchFilter) return false;
      if (query.isEmpty) return true;
      return u.email.toLowerCase().contains(query) ||
          u.displayName.toLowerCase().contains(query) ||
          u.uid.toLowerCase().contains(query);
    }).toList(growable: false);
  }

  void _recomputeDisplayedReports(AdminDashboardSnapshot snap) {
    _displayedReports = _onlyOpenReports
        ? snap.reports.where((r) => !r.isResolved).toList(growable: false)
        : snap.reports;
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await widget.state.fetchAdminDashboard();
      if (!mounted) return;
      _dateCache.clear();
      _recomputeCounts(snap);
      setState(() {
        _snapshot = snap;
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

  Future<String?> _promptAdminNote(
    BuildContext context, {
    required String title,
    String hint = 'บันทึกถึงผู้ดูแล / เหตุผล',
  }) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ยกเลิก')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('ยืนยัน')),
        ],
      ),
    );
  }

  Future<void> _updateReportStatus(AdminErrorReport report, String nextStatus) async {
    final note = await _promptAdminNote(
      context,
      title: 'อัปเดตสถานะรายงานเป็น "$nextStatus"',
      hint: 'หมายเหตุการแก้ไข (เช่น แก้เฉลยในคลังแล้ว)',
    );
    if (note == null) return;
    setState(() => _busyAction = true);
    try {
      await widget.state.adminResolveErrorReport(
        reportId: report.id,
        status: nextStatus,
        adminNote: note,
      );
      await _loadDashboard();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _reviewClaim(AdminGuaranteeClaim claim, String decision) async {
    final note = await _promptAdminNote(
      context,
      title: decision == 'approved'
          ? 'อนุมัติขยายเวลา +365 วัน'
          : 'ปฏิเสธคำขอรับประกัน',
      hint: decision == 'approved'
          ? 'เช่น ตรวจใบคะแนนรอบ ${claim.examSitting} ถูกต้อง'
          : 'ระบุสาเหตุการปฏิเสธให้ชัดเจน',
    );
    if (note == null) return;
    setState(() => _busyAction = true);
    try {
      await widget.state.adminReviewGuaranteeClaim(
        targetUid: claim.targetUid,
        claimId: claim.claimId,
        decision: decision,
        adminNote: note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'approved'
                ? 'อนุมัติและขยายเวลา Pass ให้ผู้ใช้ +365 วันเรียบร้อยแล้ว'
                : 'บันทึกผลการปฏิเสธคำขอแล้ว',
          ),
        ),
      );
      await _loadDashboard();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _setUserPass(AdminUserRecord user, String tier, {int? days}) async {
    final label = tier == 'free'
        ? 'ถอนสิทธิ์เป็น Free'
        : 'ปลดล็อก $tier${days != null ? ' ($days วัน)' : ''}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: Text('ยืนยันดำเนินการกับบัญชี ${user.email.isNotEmpty ? user.email : user.uid} ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ยกเลิก')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ยืนยัน')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busyAction = true);
    try {
      await widget.state.adminSetUserEntitlement(
        targetUid: user.uid,
        tier: tier,
        days: days,
        note: 'manual_console',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('อัปเดตสิทธิ์ของ ${user.displayLabel} เรียบร้อยแล้ว')),
      );
      await _loadDashboard();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _toggleAdminRole(AdminUserRecord user, bool makeAdmin) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(makeAdmin ? 'แต่งตั้งเป็นผู้ดูแลระบบ (Admin)' : 'ถอนสิทธิ์ผู้ดูแลระบบ'),
        content: Text(
          makeAdmin
              ? 'บัญชี ${user.email.isNotEmpty ? user.email : user.uid} จะเข้าถึงศูนย์จัดการระบบได้ทั้งหมด'
              : 'ยืนยันถอนสิทธิ์ Admin ของ ${user.email.isNotEmpty ? user.email : user.uid} ?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ยกเลิก')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ยืนยัน')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busyAction = true);
    try {
      await widget.state.adminSetAdminRole(
        targetUid: user.uid,
        isAdmin: makeAdmin,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            makeAdmin
                ? 'เพิ่มสิทธิ์ Admin เรียบร้อย (ให้ผู้ใช้ Sign out → Sign in ใหม่ 1 ครั้ง)'
                : 'ถอนสิทธิ์ Admin เรียบร้อยแล้ว',
          ),
        ),
      );
      await _loadDashboard();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  String _formatDate(String raw, {bool withTime = false}) {
    if (raw.isEmpty) return '-';
    final key = withTime ? 't:$raw' : 'd:$raw';
    final cached = _dateCache[key];
    if (cached != null) return cached;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return _dateCache[key] = raw;
    // Always display Thailand time (UTC+7) in Buddhist Era year.
    final th = parsed.toUtc().add(const Duration(hours: 7));
    final d = th.day.toString().padLeft(2, '0');
    final m = th.month.toString().padLeft(2, '0');
    final beYear = th.year + 543;
    if (!withTime) return _dateCache[key] = '$d/$m/$beYear';
    final hh = th.hour.toString().padLeft(2, '0');
    final mm = th.minute.toString().padLeft(2, '0');
    return _dateCache[key] = '$d/$m/$beYear $hh:$mm น.';
  }

  Widget _buildOverviewTab(BuildContext context, AdminDashboardSnapshot snap) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final s = snap.stats;
    final totalUsers = s.totalUsers > 0 ? s.totalUsers : snap.users.length;
    final paidUsers = s.paidUsers > 0 ? s.paidUsers : snap.users.where((u) => u.entitlementActive).length;
    final openReports = s.openReportsCount > 0 ? s.openReportsCount : snap.openReportsCount;
    final pendingClaims = s.pendingClaimsCount > 0 ? s.pendingClaimsCount : snap.pendingClaimsCount;
    final conversionPct = s.registeredUsers > 0
        ? ((paidUsers / s.registeredUsers) * 100).toStringAsFixed(1)
        : '0.0';

    Widget kpiCell(String label, String value, {String? sub, Color? accent}) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: k.surface,
            border: Border.all(color: k.line),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: t.labelSmall?.copyWith(color: k.inkMuted)),
              const SizedBox(height: 6),
              Text(
                value,
                style: t.headlineSmall?.copyWith(
                  color: accent ?? k.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(sub, style: t.labelSmall?.copyWith(color: k.inkMuted)),
              ],
            ],
          ),
        ),
      );
    }

    final recentReports = _recentOpenReports;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('ภาพรวมระบบ', style: t.titleSmall),
        const SizedBox(height: 10),
        Row(
          children: [
            kpiCell('ผู้ใช้ทั้งหมด', '$totalUsers', sub: 'ลงทะเบียน ${s.registeredUsers} • Guest ${s.guestUsers}'),
            const SizedBox(width: 10),
            kpiCell('สมาชิก Paid (Active)', '$paidUsers', sub: 'Conversion $conversionPct%', accent: k.pass),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            kpiCell('ยอดชำระรวมที่บันทึก', '฿${s.totalRevenueThb}', sub: '${s.paymentEventCount} รายการ'),
            const SizedBox(width: 10),
            kpiCell(
              'งานรอตรวจสอบ',
              '${openReports + pendingClaims}',
              sub: 'แจ้งปัญหา $openReports • เคลม $pendingClaims',
              accent: (openReports + pendingClaims) > 0 ? k.flag : k.ink,
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text('รายการแจ้งปัญหาล่าสุดที่รอตรวจ', style: t.titleSmall),
        const SizedBox(height: 8),
        if (recentReports.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: k.surface,
              border: Border.all(color: k.line),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text('ไม่มีรายการแจ้งปัญหาค้างตรวจสอบ', style: t.bodyMedium),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: k.surface,
              border: Border.all(color: k.line),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              children: [
                for (var i = 0; i < recentReports.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: k.line),
                  ListTile(
                    dense: true,
                    title: Text(recentReports[i].reason, style: t.titleSmall),
                    subtitle: Text(
                      '${recentReports[i].category.label} • ${recentReports[i].userEmail.isNotEmpty ? recentReports[i].userEmail : recentReports[i].uid}',
                      style: t.labelSmall?.copyWith(color: k.inkMuted),
                    ),
                    trailing: StatusPill(recentReports[i].status, tone: Tone.flag),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 18),
        Text('สรุปสิทธิ์ผู้ดูแล', style: t.titleSmall),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: k.surface,
            border: Border.all(color: k.line),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            'ผู้ดูแลระบบที่เปิดใช้งาน: ${s.adminUsers} บัญชี • จัดการปลดล็อกสิทธิ์/ถอนสิทธิ์ได้จากแท็บ "ผู้ใช้" โดยตรง',
            style: t.bodySmall?.copyWith(color: k.inkMuted),
          ),
        ),
      ],
    );
  }

  Widget _buildUsersTab(BuildContext context, AdminDashboardSnapshot snap) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final filtered = _filteredUsers;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'ค้นหาอีเมล, ชื่อ, หรือ UID',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() {
                    _userSearch = v;
                    _recomputeFilteredUsers(snap);
                  }),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text('ทั้งหมด (${snap.users.length})'),
                      selected: _userFilter == 'all',
                      onSelected: (_) => setState(() {
                        _userFilter = 'all';
                        _recomputeFilteredUsers(snap);
                      }),
                    ),
                    ChoiceChip(
                      label: Text('Paid ($_paidUserCount)'),
                      selected: _userFilter == 'paid',
                      onSelected: (_) => setState(() {
                        _userFilter = 'paid';
                        _recomputeFilteredUsers(snap);
                      }),
                    ),
                    ChoiceChip(
                      label: Text('Admin ($_adminUserCount)'),
                      selected: _userFilter == 'admin',
                      onSelected: (_) => setState(() {
                        _userFilter = 'admin';
                        _recomputeFilteredUsers(snap);
                      }),
                    ),
                    ChoiceChip(
                      label: Text('Guest ($_guestUserCount)'),
                      selected: _userFilter == 'guest',
                      onSelected: (_) => setState(() {
                        _userFilter = 'guest';
                        _recomputeFilteredUsers(snap);
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: PrepCard(
                elevated: false,
                child: Text('ไม่พบบัญชีที่ตรงกับเงื่อนไขการค้นหา', style: t.bodyMedium),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList.builder(
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final u = filtered[i];
                final isFirst = i == 0;
                final isLast = i == filtered.length - 1;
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
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AdminUserDetailScreen(state: widget.state, user: u),
                        ),
                      ),
                      title: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(u.displayLabel, style: t.titleSmall),
                          if (u.isAdmin) const StatusPill('Admin', tone: Tone.action),
                          StatusPill(
                            u.tierLabel,
                            tone: u.entitlementActive ? Tone.pass : Tone.neutral,
                          ),
                        ],
                      ),
                      subtitle: Text(
                        [
                          if (u.email.isNotEmpty) u.email,
                          if (u.entitlementActive && u.expiresAt != null)
                            'หมดอายุ ${_formatDate(u.expiresAt!)}',
                          if (u.lastSignInAt.isNotEmpty)
                            'เข้าล่าสุด ${_formatDate(u.lastSignInAt, withTime: true)}',
                        ].join(' • '),
                        style: t.labelSmall?.copyWith(color: k.inkMuted),
                      ),
                      trailing: PopupMenuButton<String>(
                        enabled: !_busyAction,
                        tooltip: 'จัดการสิทธิ์',
                        onSelected: (action) {
                          switch (action) {
                            case 'detail':
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AdminUserDetailScreen(state: widget.state, user: u),
                                ),
                              );
                            case 'sprint30':
                              _setUserPass(u, 'sprint30', days: 30);
                            case 'season180':
                              _setUserPass(u, 'season180', days: 180);
                            case 'annual365':
                              _setUserPass(u, 'annual365', days: 365);
                            case 'admin_lifetime':
                              _setUserPass(u, 'annual365', days: 3650);
                            case 'revoke':
                              _setUserPass(u, 'free');
                            case 'make_admin':
                              _toggleAdminRole(u, true);
                            case 'remove_admin':
                              _toggleAdminRole(u, false);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'detail', child: Text('ดูประวัติการสอบละเอียด')),
                          const PopupMenuDivider(),
                          const PopupMenuItem(value: 'sprint30', child: Text('ให้สิทธิ์ Sprint 30 วัน')),
                          const PopupMenuItem(value: 'season180', child: Text('ให้สิทธิ์ Season 180 วัน')),
                          const PopupMenuItem(value: 'annual365', child: Text('ให้สิทธิ์ Annual 365 วัน')),
                          const PopupMenuItem(value: 'admin_lifetime', child: Text('ให้สิทธิ์ระยะยาว (10 ปี)')),
                          const PopupMenuItem(value: 'revoke', child: Text('ถอนสิทธิ์กลับเป็น Free')),
                          const PopupMenuDivider(),
                          if (!u.isAdmin && !u.isAnonymous)
                            const PopupMenuItem(value: 'make_admin', child: Text('แต่งตั้งเป็น Admin')),
                          if (u.isAdmin)
                            const PopupMenuItem(value: 'remove_admin', child: Text('ถอนสิทธิ์ Admin')),
                        ],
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

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final snap = _snapshot ?? const AdminDashboardSnapshot();

    final displayedReports = _displayedReports;

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: k.ground,
        appBar: AppBar(
          title: const Text('ศูนย์จัดการระบบ (Admin Inbox)'),
          backgroundColor: k.surface,
          surfaceTintColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: 'รีเฟรชข้อมูล',
              onPressed: (_loading || _busyAction) ? null : _loadDashboard,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              const Tab(text: 'ภาพรวม'),
              Tab(text: 'ผู้ใช้ (${snap.users.length})'),
              Tab(text: 'แจ้งปัญหา (${snap.openReportsCount})'),
              Tab(text: 'เคลมประกัน (${snap.pendingClaimsCount})'),
              Tab(text: 'Logs (${snap.logs.length})'),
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
                          Icon(Icons.lock_outline_rounded, size: 40, color: k.miss),
                          const SizedBox(height: 10),
                          Text(_error!, textAlign: TextAlign.center, style: t.bodyMedium),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: _loadDashboard, child: const Text('ลองโหลดใหม่')),
                        ],
                      ),
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: TabBarView(
                        children: [
                          // 1. Overview KPIs
                          _buildOverviewTab(context, snap),

                          // 2. Users & Entitlement Management
                          _buildUsersTab(context, snap),

                          // 3. Error Reports Inbox (virtualized, flat cards to eliminate Web shadow blur jank)
                          CustomScrollView(
                            slivers: [
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                                sliver: SliverToBoxAdapter(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'รายงานปัญหาข้อสอบและแอป (${displayedReports.length} รายการ)',
                                          style: t.titleSmall,
                                        ),
                                      ),
                                      FilterChip(
                                        label: const Text('เฉพาะที่รอตรวจ'),
                                        selected: _onlyOpenReports,
                                        onSelected: (v) => setState(() {
                                          _onlyOpenReports = v;
                                          _recomputeDisplayedReports(snap);
                                        }),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (displayedReports.isEmpty)
                                SliverPadding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  sliver: SliverToBoxAdapter(
                                    child: PrepCard(
                                      elevated: false,
                                      child: Text('ไม่มีรายการค้างตรวจสอบในหมวดนี้', style: t.bodyMedium),
                                    ),
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  sliver: SliverList.separated(
                                    itemCount: displayedReports.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                                    itemBuilder: (ctx, i) {
                                      final r = displayedReports[i];
                                      return RepaintBoundary(
                                        child: PrepCard(
                                          elevated: false,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: [
                                                  StatusPill(r.category.label, tone: Tone.action),
                                                  StatusPill(
                                                    r.status,
                                                    tone: r.status == 'resolved'
                                                        ? Tone.pass
                                                        : r.status == 'dismissed'
                                                            ? Tone.neutral
                                                            : Tone.flag,
                                                  ),
                                                  if (r.itemId != null)
                                                    StatusPill('ID: ${r.itemId}', tone: Tone.neutral),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Text(r.reason, style: t.titleSmall),
                                              if (r.detail.isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Text(r.detail, style: t.bodySmall),
                                              ],
                                              const SizedBox(height: 6),
                                              Text(
                                                'ผู้แจ้ง: ${r.userEmail.isNotEmpty ? r.userEmail : r.uid} • ${_formatDate(r.createdAt, withTime: true)}',
                                                style: t.labelSmall?.copyWith(color: k.inkMuted),
                                              ),
                                              if (r.adminNote.isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                Text(
                                                  'บันทึกแอดมิน: ${r.adminNote}',
                                                  style: t.bodySmall?.copyWith(color: k.pass),
                                                ),
                                              ],
                                              const SizedBox(height: 10),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 6,
                                                children: [
                                                  OutlinedButton(
                                                    onPressed: _busyAction ? null : () => _updateReportStatus(r, 'in_review'),
                                                    child: const Text('กำลังตรวจ'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: _busyAction ? null : () => _updateReportStatus(r, 'resolved'),
                                                    child: const Text('แก้ไขแล้ว'),
                                                  ),
                                                  TextButton(
                                                    onPressed: _busyAction ? null : () => _updateReportStatus(r, 'dismissed'),
                                                    child: const Text('ปิดเรื่อง'),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),

                          // 4. Guarantee Claims Review (virtualized, flat cards)
                          snap.claims.isEmpty
                              ? ListView(
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    PrepCard(
                                      elevated: false,
                                      child: Text('ยังไม่มีคำขอรับประกันเข้ามา', style: t.bodyMedium),
                                    ),
                                  ],
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: snap.claims.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                                  itemBuilder: (ctx, i) {
                                    final c = snap.claims[i];
                                    return RepaintBoundary(
                                      child: PrepCard(
                                        elevated: false,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 6,
                                              children: [
                                                StatusPill(
                                                  c.status,
                                                  tone: c.status == 'approved'
                                                      ? Tone.pass
                                                      : c.status == 'rejected'
                                                          ? Tone.miss
                                                          : Tone.flag,
                                                ),
                                                StatusPill('${c.attemptsAtClaim} ข้อ', tone: Tone.neutral),
                                                StatusPill('${c.mocksAtClaim} Mock', tone: Tone.neutral),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text('รอบสอบ: ${c.examSitting}', style: t.titleSmall),
                                            if (c.proofNote.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text('อ้างอิงผลสอบ: ${c.proofNote}', style: t.bodySmall),
                                            ],
                                            const SizedBox(height: 4),
                                            Text(
                                              'UID: ${c.targetUid} • ยื่นเมื่อ ${_formatDate(c.createdAt, withTime: true)}',
                                              style: t.labelSmall?.copyWith(color: k.inkMuted),
                                            ),
                                            if (c.adminNote.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Text('หมายเหตุแอดมิน: ${c.adminNote}', style: t.bodySmall),
                                            ],
                                            if (c.isPending) ...[
                                              const SizedBox(height: 10),
                                              Row(
                                                children: [
                                                  FilledButton(
                                                    onPressed: _busyAction ? null : () => _reviewClaim(c, 'approved'),
                                                    child: const Text('อนุมัติ (+365 วัน)'),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  OutlinedButton(
                                                    onPressed: _busyAction ? null : () => _reviewClaim(c, 'rejected'),
                                                    child: const Text('ปฏิเสธ'),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),

                          // 5. System & Stripe Logs (virtualized)
                          snap.logs.isEmpty
                              ? ListView(
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    PrepCard(
                                      elevated: false,
                                      child: Text('ยังไม่มีบันทึกเหตุการณ์ใน system_logs', style: t.bodyMedium),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: snap.logs.length,
                                  itemBuilder: (ctx, i) {
                                    final log = snap.logs[i];
                                    final isFirst = i == 0;
                                    final isLast = i == snap.logs.length - 1;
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
                                          title: Text('${log.channel} • ${log.event}', style: t.titleSmall),
                                          subtitle: Text(
                                            [
                                              if (log.uid != null) 'UID: ${log.uid}',
                                              if (log.plan != null) 'แพ็กเกจ: ${log.plan}',
                                              if (log.source != null) 'ช่องทาง: ${log.source}',
                                              if (log.createdAt.isNotEmpty) _formatDate(log.createdAt, withTime: true),
                                            ].join(' • '),
                                          ),
                                          trailing: log.amountTotal != null
                                              ? StatusPill('฿${(log.amountTotal! / 100).round()}', tone: Tone.pass)
                                              : null,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}
