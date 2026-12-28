import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../widgets/install_pwa_guide.dart';
import '../widgets/legal_sheets.dart';
import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/sync_logic.dart';
import '../../state/user_account.dart';

/// Premier Apple HIG welcome, sign-in, and sign-up screen.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String _friendlyError(Object e) {
    if (e is FirebaseAuthException) {
      return switch (e.code) {
        'user-not-found' || 'wrong-password' || 'invalid-credential' => 'อีเมลหรือรหัสผ่านไม่ถูกต้อง',
        'email-already-in-use' => 'อีเมลนี้ถูกใช้งานแล้ว',
        'weak-password' => 'รหัสผ่านต้องมีความปลอดภัยมากขึ้น (อย่างน้อย 6 ตัวอักษร)',
        'invalid-email' => 'รูปแบบอีเมลไม่ถูกต้อง',
        'operation-not-allowed' || 'admin-restricted-operation' =>
          'ยังไม่ได้เปิดใช้งานวิธีเข้าสู่ระบบนี้ใน Firebase Console (Anonymous / Guest)',
        'popup-closed-by-user' => 'ยกเลิกการเข้าสู่ระบบ',
        _ => e.message ?? 'เกิดข้อผิดพลาดในการเข้าสู่ระบบ',
      };
    }
    return e.toString();
  }

  Future<void> _submitEmail() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await widget.state.signInWithEmail(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        displayName: _isSignUp ? _nameCtrl.text : null,
        isSignUp: _isSignUp,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitSocial(AuthProviderType provider) async {
    setState(() => _busy = true);
    try {
      await widget.state.signInWithProvider(provider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitGuest() async {
    setState(() => _busy = true);
    try {
      await widget.state.continueAsGuest();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showForgotPassword() {
    final resetCtrl = TextEditingController(text: _emailCtrl.text);
    final k = PrepTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: k.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 38, height: 5, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            Text('รีเซ็ตรหัสผ่าน', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('กรอกอีเมลที่ใช้สมัครเพื่อรับลิงก์ตั้งรหัสผ่านใหม่', style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: resetCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'อีเมล',
                hintText: 'name@example.com',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                try {
                  await widget.state.sendPasswordReset(resetCtrl.text);
                  messenger.showSnackBar(
                    const SnackBar(content: Text('ส่งลิงก์รีเซ็ตรหัสผ่านไปยังอีเมลแล้ว')),
                  );
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text(_friendlyError(e))));
                }
              },
              child: const Text('ส่งลิงก์รีเซ็ตรหัสผ่าน'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: k.ground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const InstallPwaGuide(),
                  PrepCard(
                    padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(Brand.logoBadgeAsset, width: 52, height: 52, fit: BoxFit.cover),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${Brand.appName} • ${Brand.thaiName}', style: t.titleLarge),
                                Text('เตรียมสอบ ก.พ. ภาค ก. • ป.ตรี / ป.โท', style: t.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('เข้าสู่ระบบ')),
                          ButtonSegment(value: true, label: Text('สมัครสมาชิก')),
                        ],
                        selected: {_isSignUp},
                        onSelectionChanged: _busy ? null : (v) => setState(() => _isSignUp = v.first),
                      ),
                      const SizedBox(height: 16),

                      if (_isSignUp) ...[
                        TextFormField(
                          controller: _nameCtrl,
                          maxLength: SyncLogic.maxDisplayNameLength,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'ชื่อที่แสดง (Display Name)',
                            prefixIcon: const Icon(Icons.person_outline_rounded),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                          ),
                          validator: (v) {
                            if (!_isSignUp) return null;
                            final clean = SyncLogic.sanitizeDisplayName(v ?? '');
                            return clean == null ? 'กรุณากรอกชื่อ 1–${SyncLogic.maxDisplayNameLength} ตัวอักษร' : null;
                          },
                        ),
                        const SizedBox(height: 12),
                      ],

                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'อีเมล',
                          hintText: 'learner@baigorpor.th',
                          prefixIcon: const Icon(Icons.mail_outline_rounded),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                        ),
                        validator: (v) {
                          final val = v?.trim() ?? '';
                          if (val.isEmpty || !val.contains('@')) return 'กรุณากรอกอีเมลที่ถูกต้อง';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submitEmail(),
                        decoration: InputDecoration(
                          labelText: 'รหัสผ่าน',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                        ),
                        validator: (v) {
                          if (v == null || v.length < 6) return 'รหัสผ่านต้องมีอย่างน้อย 6 ตัวอักษร';
                          return null;
                        },
                      ),

                      if (!_isSignUp)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _busy ? null : _showForgotPassword,
                            child: const Text('ลืมรหัสผ่าน?'),
                          ),
                        )
                      else
                        const SizedBox(height: 14),

                      FilledButton(
                        onPressed: _busy ? null : _submitEmail,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(_busy
                              ? 'กำลังดำเนินการ...'
                              : (_isSignUp ? 'สร้างบัญชีและเริ่มซ้อม →' : 'เข้าสู่ระบบ →')),
                        ),
                      ),
                      const SizedBox(height: 16),

                      Row(
                        children: [
                          Expanded(child: Divider(color: k.line)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text('หรือดำเนินการต่อด้วย', style: t.bodySmall),
                          ),
                          Expanded(child: Divider(color: k.line)),
                        ],
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : () => _submitSocial(AuthProviderType.apple),
                              icon: const Icon(Icons.apple_rounded, size: 20),
                              label: const Text('Apple'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : () => _submitSocial(AuthProviderType.google),
                              icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                              label: const Text('Google'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      TextButton(
                        onPressed: _busy ? null : _submitGuest,
                        child: const Text('ใช้งานแบบ Guest (ไม่ต้องล็อกอิน) →'),
                      ),
                      TextButton(
                        onPressed: () => showLegalSheet(context),
                        child: Text(
                          'นโยบายความเป็นส่วนตัว (PDPA) • ข้อตกลงการใช้งาน',
                          style: t.bodySmall?.copyWith(decoration: TextDecoration.underline),
                        ),
                      ),
                    ],
                  ),
                ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
