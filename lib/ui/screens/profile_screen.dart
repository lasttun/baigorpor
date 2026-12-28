import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/sync_logic.dart';
import '../../state/user_account.dart';
import '../../state/webbook_links.dart';
import '../widgets/account_sheets.dart';
import '../widgets/legal_sheets.dart';
import '../widgets/mascot_evolution_dialog.dart';
import '../widgets/report_issue_sheet.dart';
import '../widgets/sheets.dart';
import '../widgets/user_avatar.dart';
import 'admin_inbox_screen.dart';

/// Full-featured Premier Profile, Security, Logout, and Account Deletion screen.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.state.currentUser.displayName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmLogout() async {
    final k = PrepTokens.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: k.surface,
        title: const Text('ออกจากระบบ'),
        content: Text(
          widget.state.currentUser.isGuest
              ? 'ต้องการกลับไปยังหน้าเข้าสู่ระบบหรือไม่?'
              : 'คุณต้องการออกจากระบบใช่หรือไม่? ข้อมูลการฝึกในเครื่องนี้จะยังคงอยู่ปลอดภัย',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ยกเลิก')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ออกจากระบบ')),
        ],
      ),
    );
    if (ok == true) {
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      await widget.state.signOut();
    }
  }

  void _showChangePasswordSheet() {
    final k = PrepTokens.of(context);
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: k.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
              const SizedBox(height: 14),
              Text('เปลี่ยนรหัสผ่าน', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              TextFormField(
                controller: curCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'รหัสผ่านปัจจุบัน',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'กรุณากรอกรหัสผ่านปัจจุบัน' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: newCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'รหัสผ่านใหม่ (อย่างน้อย 6 ตัวอักษร)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                ),
                validator: (v) => (v == null || v.length < 6) ? 'รหัสผ่านใหม่ต้องมีอย่างน้อย 6 ตัวอักษร' : null,
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  if (!(formKey.currentState?.validate() ?? false)) return;
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(ctx);
                  try {
                    await widget.state.updatePassword(
                      newCtrl.text,
                      currentPassword: curCtrl.text,
                    );
                    messenger.showSnackBar(
                      const SnackBar(content: Text('อัปเดตรหัสผ่านเรียบร้อยแล้ว')),
                    );
                  } on FirebaseAuthException catch (e) {
                    final msg = switch (e.code) {
                      'wrong-password' || 'invalid-credential' => 'รหัสผ่านปัจจุบันไม่ถูกต้อง',
                      'weak-password' => 'รหัสผ่านใหม่ต้องซับซ้อนมากขึ้น (อย่างน้อย 6 ตัวอักษร)',
                      'requires-recent-login' => 'เซสชันหมดอายุ กรุณาออกจากระบบแล้วเข้าสู่ระบบใหม่',
                      _ => e.message ?? 'ไม่สามารถเปลี่ยนรหัสผ่านได้',
                    };
                    messenger.showSnackBar(SnackBar(content: Text(msg)));
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('ไม่สามารถเปลี่ยนรหัสผ่านได้: $e')),
                    );
                  }
                },
                child: const Text('บันทึกรหัสผ่านใหม่'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final s = widget.state;
        final user = s.currentUser;
        final unlockedCount = s.achievements.where((a) => a.unlocked).length;
        final createdDate = '${user.createdAt.day}/${user.createdAt.month}/${user.createdAt.year}';

        return Scaffold(
          backgroundColor: k.ground,
          appBar: AppBar(
            title: const Text('โปรไฟล์และบัญชี'),
            backgroundColor: k.surface,
            surfaceTintColor: Colors.transparent,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                children: [
                  // 1. Hero Profile Card
                  PrepCard(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                InkWell(
                                  onTap: () => pickAndSaveProfilePhoto(context, s),
                                  borderRadius: BorderRadius.circular(999),
                                  child: UserAvatar(state: s, radius: 30, showCameraBadge: true),
                                ),
                                Positioned(
                                  left: -4,
                                  bottom: -2,
                                  child: InkWell(
                                    onTap: () => showMascotEvolutionDialog(context, state: s),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: k.surface,
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: k.stamp, width: 1.4),
                                      ),
                                      child: Text('Lv.${s.masteryRank}', style: t.labelSmall),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(user.displayName, style: t.titleMedium),
                                  Text(user.email, style: t.bodySmall),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      StatusPill(user.provider.label, tone: user.isGuest ? Tone.neutral : Tone.pass),
                                      StatusPill('สมาชิกตั้งแต่ $createdDate', tone: Tone.neutral),
                                      _SyncStatusPill(sync: s.syncState, isGuest: user.isGuest),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: k.ground,
                            borderRadius: BorderRadius.circular(k.rMd),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _ProfileMetric(label: 'ทำแล้ว', value: '${s.attempts.length} ข้อ'),
                              _ProfileMetric(label: 'ตราความสำเร็จ', value: '$unlockedCount / 12'),
                              _ProfileMetric(label: 'เกณฑ์สอบ', value: s.currentTrack.label),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Edit Profile & Exam Track
                  PrepCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ข้อมูลผู้สอบ', style: t.titleSmall),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => pickAndSaveProfilePhoto(context, s),
                              icon: const Icon(Icons.photo_library_rounded, size: 17),
                              label: Text(s.hasCustomAvatar ? 'เปลี่ยนรูปโปรไฟล์' : 'อัปโหลดรูปโปรไฟล์'),
                            ),
                            if (s.hasCustomAvatar)
                              TextButton.icon(
                                onPressed: () async {
                                  await s.removeProfilePhoto();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('ลบรูปโปรไฟล์แล้ว')),
                                    );
                                  }
                                },
                                icon: Icon(Icons.delete_outline_rounded, size: 17, color: k.miss),
                                label: Text('ลบรูป', style: TextStyle(color: k.miss)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameCtrl,
                          maxLength: SyncLogic.maxDisplayNameLength,
                          decoration: InputDecoration(
                            labelText: 'ชื่อที่แสดง (Display Name)',
                            helperText: 'ไม่เกิน ${SyncLogic.maxDisplayNameLength} ตัวอักษร',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                            suffixIcon: TextButton(
                              onPressed: () async {
                                final ok = await s.updateDisplayName(_nameCtrl.text);
                                if (ok) {
                                  _nameCtrl.text = s.currentUser.displayName;
                                }
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? 'บันทึกชื่อโปรไฟล์แล้ว'
                                            : 'กรุณากรอกชื่อ 1–${SyncLogic.maxDisplayNameLength} ตัวอักษร',
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: const Text('บันทึก'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text('ระดับวุฒิเป้าหมาย', style: t.labelMedium),
                        const SizedBox(height: 6),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 'bachelor', label: Text('ป.ตรี (60/50/60)')),
                            ButtonSegment(value: 'master', label: Text('ป.โท (65/50/60)')),
                          ],
                          selected: {s.trackId},
                          onSelectionChanged: (v) => s.setTrack(v.first),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2.5 App Display Preferences, Exam Goal & Package (Apple HIG separation of Settings)
                  Material(
                    color: k.surface,
                    borderRadius: BorderRadius.circular(k.rLg),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.workspace_premium_rounded, color: s.hasExamPass ? k.pass : k.action),
                          title: const Text('แพ็กเกจ & สิทธิ์การใช้งาน'),
                          subtitle: Text(
                            Brand.betaUnlockAll
                                ? '${user.provider.label} • เปิดฟรีครบช่วง Beta (Pass ${Brand.priceSeason180}–${Brand.priceAnnual365})'
                                : '${s.entitlement.tier.label} • จ่ายครั้งเดียว ไม่มีต่ออายุอัตโนมัติ',
                          ),
                          trailing: StatusPill(
                            s.hasExamPass ? 'เปิดใช้แล้ว' : 'อัปเกรด',
                            tone: s.hasExamPass ? Tone.pass : Tone.action,
                          ),
                          onTap: () => showPaywallSheet(context, state: s),
                        ),
                        Divider(height: 1, color: k.line),
                        ListTile(
                          leading: const Icon(Icons.local_fire_department_rounded),
                          title: const Text('เป้าเติมไฟประจำวัน & วันสอบจริง'),
                          subtitle: Text('เป้าวันละ ${s.dailyGoalCount} ข้อ • เหลืออีก ${s.targetDays} วันสอบจริง'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showOnboardingSheet(context, s),
                        ),
                        Divider(height: 1, color: k.line),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              runSpacing: 8,
                              children: [
                                Text('ขนาดตัวอักษรข้อสอบ', style: t.titleSmall),
                                SegmentedButton<double>(
                                  showSelectedIcon: false,
                                  segments: const [
                                    ButtonSegment(value: 14.0, label: Text('เล็ก')),
                                    ButtonSegment(value: 16.0, label: Text('กลาง')),
                                    ButtonSegment(value: 18.0, label: Text('ใหญ่')),
                                  ],
                                  selected: {s.quizFontSize},
                                  onSelectionChanged: (v) => s.setQuizFontSize(v.first),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Divider(height: 1, color: k.line),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    Text('รูปแบบตัวอักษรไทย', style: t.titleSmall),
                                    SegmentedButton<bool>(
                                      showSelectedIcon: false,
                                      segments: const [
                                        ButtonSegment(value: false, label: Text('ไม่มีหัว')),
                                        ButtonSegment(value: true, label: Text('มีหัว (จุฬาภรณ์ฯ)')),
                                      ],
                                      selected: {s.useLoopedFont},
                                      onSelectionChanged: (v) => s.setUseLoopedFont(v.first),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.useLoopedFont
                                    ? 'ตัวอย่าง: ก.พ. ภาค ก. — มีหัวชัดเจน อ่านแยกตัวอักษรคล้ายกันง่าย (จุฬาภรณ์ลิขิต)'
                                    : 'ตัวอย่าง: ก.พ. ภาค ก. — ไม่มีหัว ทันสมัย อ่านไวสบายตา (LINE Seed Sans TH)',
                                style: t.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, color: k.line),
                        SwitchListTile.adaptive(
                          secondary: const Icon(Icons.dark_mode_rounded),
                          title: const Text('โหมดอ่านกลางคืน (Night Study)'),
                          value: s.themeMode == ThemeMode.dark,
                          onChanged: (v) => s.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
                        ),
                        Divider(height: 1, color: k.line),
                        SwitchListTile.adaptive(
                          secondary: const Icon(Icons.volume_up_rounded),
                          title: const Text('เสียงเอฟเฟกต์ตอนตอบถูก/ผิด'),
                          subtitle: const Text('เปิดเสียงแจ้งผลทันทีระหว่างตะลุยฝึก'),
                          value: s.soundEnabled,
                          onChanged: s.setSoundEnabled,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3. Account Security
                  Material(
                    color: k.surface,
                    borderRadius: BorderRadius.circular(k.rLg),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        if (user.isGuest)
                          ListTile(
                            leading: const Icon(Icons.link_rounded),
                            title: const Text('เชื่อมบัญชีเพื่อซิงก์ข้อมูล'),
                            subtitle: const Text('เข้าสู่ระบบด้วยอีเมล, Apple หรือ Google'),
                            trailing: const StatusPill('Guest', tone: Tone.action),
                            onTap: () async {
                              Navigator.of(context).popUntil((r) => r.isFirst);
                              await s.signOut(preserveGuestLocalData: true);
                            },
                          )
                        else ...[
                          if (user.provider == AuthProviderType.email) ...[
                            ListTile(
                              leading: Icon(
                                s.isEmailVerified ? Icons.mark_email_read_rounded : Icons.mark_email_unread_rounded,
                                color: s.isEmailVerified ? k.pass : k.flag,
                              ),
                              title: Text(s.isEmailVerified ? 'ยืนยันอีเมลเรียบร้อยแล้ว' : 'ยังไม่ได้ยืนยันอีเมล'),
                              subtitle: Text(
                                s.isEmailVerified
                                    ? 'บัญชีพร้อมซิงก์และกู้คืนรหัสผ่าน'
                                    : 'กดเพื่อส่งลิงก์ยืนยันไปยัง ${user.email}',
                              ),
                              trailing: s.isEmailVerified
                                  ? const StatusPill('ยืนยันแล้ว', tone: Tone.pass)
                                  : TextButton(
                                      onPressed: () async {
                                        final messenger = ScaffoldMessenger.of(context);
                                        await s.sendEmailVerification();
                                        messenger.showSnackBar(
                                          const SnackBar(content: Text('ส่งลิงก์ยืนยันไปยังอีเมลแล้ว')),
                                        );
                                      },
                                      child: const Text('ส่งลิงก์'),
                                    ),
                              onTap: s.isEmailVerified ? null : s.refreshUser,
                            ),
                            Divider(height: 1, color: k.line),
                          ],
                          ListTile(
                            leading: const Icon(Icons.lock_reset_rounded),
                            title: const Text('เปลี่ยนรหัสผ่าน'),
                            subtitle: const Text('อัปเดตรหัสผ่านเพื่อความปลอดภัยของบัญชี'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: _showChangePasswordSheet,
                          ),
                          Divider(height: 1, color: k.line),
                          ListTile(
                            leading: Icon(
                              s.syncState.status == SyncStatus.pendingOffline
                                  ? Icons.cloud_off_rounded
                                  : Icons.cloud_done_rounded,
                              color: s.syncState.status == SyncStatus.error
                                  ? k.miss
                                  : (s.syncState.status == SyncStatus.pendingOffline ? k.flag : k.pass),
                            ),
                            title: Text(_syncHeadline(s.syncState)),
                            subtitle: Text(_syncSubtitle(s.syncState)),
                            trailing: TextButton(
                              onPressed: s.syncState.status == SyncStatus.syncing
                                  ? null
                                  : () async {
                                      final messenger = ScaffoldMessenger.of(context);
                                      await s.syncNow();
                                      if (!mounted) return;
                                      messenger.showSnackBar(
                                        SnackBar(content: Text(_syncHeadline(s.syncState))),
                                      );
                                    },
                              child: Text(s.syncState.status == SyncStatus.syncing ? 'กำลังซิงก์' : 'ซิงก์ทันที'),
                            ),
                          ),
                        ],
                        Divider(height: 1, color: k.line),
                        ListTile(
                          leading: const Icon(Icons.verified_user_outlined),
                          title: Text('สิทธิ์การใช้งาน: ${s.entitlement.tier.label}'),
                          subtitle: Text(
                            'เกณฑ์รับประกันขยายเวลาฟรี 1 ปี: ซ้อม ${s.attempts.length}/${Brand.guaranteeMinAttempts} ข้อ • Mock ${s.results.length}/${Brand.guaranteeMinMocks} ชุด',
                          ),
                          trailing: StatusPill(
                            s.guaranteeStatus.isQualified
                                ? 'ยื่นขอขยายฟรี →'
                                : (s.hasExamPass ? 'Active' : 'Free'),
                            tone: s.hasExamPass ? Tone.pass : Tone.neutral,
                          ),
                          onTap: () => showGuaranteeClaimSheet(context, s),
                        ),
                        Divider(height: 1, color: k.line),
                        ListTile(
                          leading: const Icon(Icons.report_problem_outlined),
                          title: const Text('แจ้งปัญหา / ข้อสอบผิดถึงทีมงาน'),
                          subtitle: const Text('ส่งรายงานบั๊ก ปัญหาชำระเงิน หรือข้อเสนอแนะ'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showErrorReportSheet(
                            context,
                            s,
                            initialCategory: ErrorReportCategory.appBug,
                            screenContext: 'profile_support',
                          ),
                        ),
                        if (s.isAdmin) ...[
                          Divider(height: 1, color: k.line),
                          ListTile(
                            leading: Icon(Icons.admin_panel_settings_rounded, color: k.action),
                            title: const Text('ศูนย์จัดการระบบ (Admin Inbox)'),
                            subtitle: const Text('ตรวจรายงานข้อสอบผิด เคลมประกัน และ Stripe logs'),
                            trailing: const StatusPill('Admin', tone: Tone.action),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => AdminInboxScreen(state: s)),
                            ),
                          ),
                        ],
                        Divider(height: 1, color: k.line),
                        ListTile(
                          leading: Icon(Icons.menu_book_rounded, color: k.action),
                          title: const Text('ตำราดิจิทัล (Webbook)'),
                          subtitle: Text(
                            s.webbookCompletedChapters > 0
                                ? 'อ่านแล้ว ${s.webbookCompletedChapters}/${WebbookLinks.totalChapters} บท • book.baigorpor.com'
                                : 'บทเรียนเต็ม 3 เล่ม 21 บท พร้อมตัวอย่างข้อสอบทีละขั้น',
                          ),
                          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                          onTap: () => WebbookLinks.open(WebbookLinks.baseUrl),
                        ),
                        Divider(height: 1, color: k.line),
                        ListTile(
                          leading: const Icon(Icons.privacy_tip_outlined),
                          title: const Text('นโยบายความเป็นส่วนตัว (PDPA) และข้อตกลง'),
                          subtitle: const Text('สิทธิเจ้าของข้อมูลและรายละเอียดการจัดเก็บ'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showLegalSheet(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. Logout & Danger Zone (Delete Account)
                  OutlinedButton.icon(
                    onPressed: _confirmLogout,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('ออกจากระบบ (Logout)'),
                  ),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: k.missTint,
                      borderRadius: BorderRadius.circular(k.rLg),
                      border: Border.all(color: k.miss.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('โซนอันตราย (Danger Zone)', style: t.titleSmall?.copyWith(color: k.miss)),
                              const SizedBox(height: 2),
                              Text('ลบบัญชีและข้อมูลการฝึกทั้งหมดออกจากระบบถาวร', style: t.bodySmall),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: k.miss, foregroundColor: Colors.white),
                          onPressed: () => showDeleteAccountSheet(context, s),
                          child: const Text('ลบบัญชี'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileMetric extends StatelessWidget {
  const _ProfileMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value, style: t.titleSmall),
        Text(label, style: t.bodySmall),
      ],
    );
  }
}

class _SyncStatusPill extends StatelessWidget {
  const _SyncStatusPill({required this.sync, required this.isGuest});
  final SyncStateSnapshot sync;
  final bool isGuest;

  @override
  Widget build(BuildContext context) {
    if (isGuest) {
      return const StatusPill('บันทึกในเครื่อง', tone: Tone.neutral);
    }
    return switch (sync.status) {
      SyncStatus.syncing => const StatusPill('กำลังซิงก์...', tone: Tone.action),
      SyncStatus.synced => const StatusPill('Cloud ซิงก์แล้ว', tone: Tone.pass),
      SyncStatus.pendingOffline => StatusPill('รอซิงก์ (${sync.pendingCount})', tone: Tone.flag),
      SyncStatus.error => const StatusPill('ซิงก์ขัดข้อง', tone: Tone.miss),
      SyncStatus.idle => const StatusPill('พร้อมซิงก์อัตโนมัติ', tone: Tone.neutral),
    };
  }
}

String _syncHeadline(SyncStateSnapshot sync) => switch (sync.status) {
      SyncStatus.syncing => 'กำลังซิงก์ข้อมูลกับ Cloud...',
      SyncStatus.synced => 'ซิงก์ข้อมูลกับ Cloud ล่าสุดแล้ว',
      SyncStatus.pendingOffline => 'มี ${sync.pendingCount} รายการรอซิงก์เมื่อออนไลน์',
      SyncStatus.error => 'ซิงก์ไม่สำเร็จ กรุณาลองใหม่',
      SyncStatus.idle => 'พร้อมซิงก์ข้อมูลข้ามอุปกรณ์',
    };

String _syncSubtitle(SyncStateSnapshot sync) {
  final ts = sync.lastSyncedAt;
  if (sync.status == SyncStatus.error && sync.lastError != null) {
    return sync.lastError!;
  }
  if (ts == null) return 'เก็บประวัติแบบแบ่งรายเดือนเพื่อรองรับไม่จำกัด';
  final hh = ts.hour.toString().padLeft(2, '0');
  final mm = ts.minute.toString().padLeft(2, '0');
  return 'อัปเดตล่าสุด $hh:$mm น. • แบ่งเก็บรายเดือนอัตโนมัติ';
}
