import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/sync_logic.dart';
import '../../state/user_account.dart';
import 'user_avatar.dart';

/// Premier Account Management & Profile Sheet.
Future<void> showAccountSheet(BuildContext context, AppState state) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  final user = state.currentUser;
  final nameCtrl = TextEditingController(text: user.displayName);
  final unlockedCount = state.achievements.where((a) => a.unlocked).length;

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            Row(
              children: [
                UserAvatar(state: state, radius: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.displayName, style: t.titleMedium),
                      Text(user.email, style: t.bodySmall),
                    ],
                  ),
                ),
                StatusPill(user.provider.label, tone: user.isGuest ? Tone.neutral : Tone.pass),
              ],
            ),
            const SizedBox(height: 14),

            PrepCard(
              color: k.ground,
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MiniStat(label: 'ข้อที่ทำแล้ว', value: '${state.attempts.length}'),
                  _MiniStat(label: 'ตราที่ปลดล็อก', value: '$unlockedCount/12'),
                  _MiniStat(label: 'เกณฑ์สอบ', value: state.currentTrack.label),
                ],
              ),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: nameCtrl,
              maxLength: SyncLogic.maxDisplayNameLength,
              decoration: InputDecoration(
                labelText: 'ชื่อที่แสดง (Display Name)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                suffixIcon: TextButton(
                  onPressed: () async {
                    final ok = await state.updateDisplayName(nameCtrl.text);
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'บันทึกชื่อผู้ใช้แล้ว'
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
            const SizedBox(height: 14),

            if (user.isGuest)
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await state.signOut();
                },
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('เข้าสู่ระบบ / สมัครสมาชิกเพื่อซิงก์ข้อมูล'),
              )
            else
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await state.signOut();
                },
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('ออกจากระบบ'),
              ),
            const SizedBox(height: 12),

            // Danger Zone (PDPA / App Store Guideline 5.1.1(v))
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: k.missTint,
                borderRadius: BorderRadius.circular(k.rMd),
                border: Border.all(color: k.miss.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('โซนอันตราย (Danger Zone)', style: t.titleSmall?.copyWith(color: k.miss)),
                        Text('ลบบัญชีและข้อมูลการฝึกทั้งหมดออกจากระบบถาวร', style: t.bodySmall),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      showDeleteAccountSheet(context, state);
                    },
                    child: Text('ลบบัญชี', style: TextStyle(color: k.miss, fontWeight: FontWeight.w700)),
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

/// Two-step destructive confirmation sheet for permanent account & data deletion.
Future<void> showDeleteAccountSheet(BuildContext context, AppState state) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  final confirmCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();
  var requirePassword = state.needsRecentLoginForDelete && state.currentUser.provider == AuthProviderType.email;
  var busy = false;
  String? errorMsg;

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final canDelete = !busy &&
            confirmCtrl.text.trim() == 'ลบ' &&
            (!requirePassword || passwordCtrl.text.length >= 6);
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: k.miss, size: 26),
                    const SizedBox(width: 8),
                    Expanded(child: Text('ยืนยันการลบบัญชีถาวร', style: t.titleLarge?.copyWith(color: k.miss))),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'การลบนี้ไม่สามารถย้อนกลับได้ ข้อมูลต่อไปนี้ของ ${Brand.thaiName} จะถูกลบออกทั้งหมด:',
                  style: t.bodyMedium,
                ),
                const SizedBox(height: 8),
                PrepCard(
                  color: k.ground,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('• ประวัติการทำข้อสอบทั้งหมด (${state.attempts.length} ข้อ)', style: t.bodySmall),
                      Text('• คิวทวนซ้ำ SM-2 และผลสอบจำลอง e-Exam', style: t.bodySmall),
                      Text('• ตราความสำเร็จ 12 เหรียญและข้อมูลโปรไฟล์', style: t.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  onChanged: (_) => setModalState(() => errorMsg = null),
                  decoration: InputDecoration(
                    labelText: 'พิมพ์คำว่า "ลบ" เพื่อยืนยัน',
                    hintText: 'ลบ',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                  ),
                ),
                if (requirePassword) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: true,
                    onChanged: (_) => setModalState(() => errorMsg = null),
                    decoration: InputDecoration(
                      labelText: 'รหัสผ่านปัจจุบัน (ยืนยันตัวตนก่อนลบ)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                    ),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: TextStyle(color: k.miss, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: k.miss, foregroundColor: Colors.white),
                  onPressed: canDelete
                      ? () async {
                          setModalState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          final nav = Navigator.of(context);
                          try {
                            await state.deleteAccount(
                              reauthPassword: requirePassword ? passwordCtrl.text : null,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            nav.popUntil((r) => r.isFirst);
                          } on FirebaseAuthException catch (e) {
                            setModalState(() {
                              busy = false;
                              if (e.code == 'requires-recent-login' && state.currentUser.provider == AuthProviderType.email) {
                                requirePassword = true;
                                errorMsg = 'กรุณากรอกรหัสผ่านปัจจุบันเพื่อยืนยันตัวตนก่อนลบบัญชี';
                              } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
                                errorMsg = 'รหัสผ่านไม่ถูกต้อง';
                              } else {
                                errorMsg = e.message ?? 'ไม่สามารถลบบัญชีได้ กรุณาลองใหม่';
                              }
                            });
                          } catch (e) {
                            setModalState(() {
                              busy = false;
                              errorMsg = 'เกิดข้อผิดพลาด: $e';
                            });
                          }
                        }
                      : null,
                  child: Text(busy ? 'กำลังลบบัญชี...' : 'ลบบัญชีและข้อมูลถาวร'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('ยกเลิก'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value, style: t.titleMedium),
        Text(label, style: t.bodySmall),
      ],
    );
  }
}
