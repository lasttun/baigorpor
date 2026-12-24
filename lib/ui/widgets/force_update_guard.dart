import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../brand.dart';

/// Enforces minimum mobile app version from `meta/app_config` when running on
/// native iOS/Android builds (`!kIsWeb`). Fails open on network/auth errors.
class ForceUpdateGuard extends StatefulWidget {
  const ForceUpdateGuard({super.key, required this.child});
  final Widget child;

  @override
  State<ForceUpdateGuard> createState() => _ForceUpdateGuardState();
}

class _ForceUpdateGuardState extends State<ForceUpdateGuard> {
  bool _needsUpdate = false;
  String _minVersion = Brand.appVersion;
  String _storeUrl = '';

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    if (kIsWeb || Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    try {
      final doc = await FirebaseFirestore.instance.collection('meta').doc('app_config').get();
      if (!doc.exists || !mounted) return;
      final data = doc.data() ?? const <String, dynamic>{};
      final minVer = (data['min_version'] ?? '').toString().trim();
      if (minVer.isEmpty || !_isUpdateRequired(Brand.appVersion, minVer)) return;
      final isIos = defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS;
      final url = (isIos ? data['store_link_ios'] : data['store_link_android'])?.toString().trim() ?? '';
      if (!mounted) return;
      setState(() {
        _needsUpdate = true;
        _minVersion = minVer;
        _storeUrl = url;
      });
    } catch (_) {
      // Fail open so offline study continues uninterrupted.
    }
  }

  static bool _isUpdateRequired(String current, String minVersion) {
    final currParts = current.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    final minParts = minVersion.split('.').map((e) => int.tryParse(e.trim()) ?? 0).toList();
    while (currParts.length < 3) {
      currParts.add(0);
    }
    while (minParts.length < 3) {
      minParts.add(0);
    }
    for (var i = 0; i < 3; i++) {
      if (currParts[i] < minParts[i]) return true;
      if (currParts[i] > minParts[i]) return false;
    }
    return false;
  }

  Future<void> _openStore() async {
    if (_storeUrl.isEmpty) return;
    final uri = Uri.tryParse(_storeUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_needsUpdate) return widget.child;
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: k.paper,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: k.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: k.line),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'กรุณาอัปเดตแอป Baigorpor เวอร์ชันใหม่',
                      style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'เวอร์ชันปัจจุบัน ${Brand.appVersion} ต่ำกว่าขั้นต่ำที่รองรับ ($_minVersion) เพื่อความถูกต้องของข้อสอบ ก.พ. 2570 และข้อมูลซิงก์ กรุณาอัปเดตก่อนใช้งานต่อ',
                      style: t.bodyMedium?.copyWith(color: k.inkMuted, height: 1.6),
                      textAlign: TextAlign.center,
                    ),
                    if (_storeUrl.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _openStore,
                        child: const Text('เปิดหน้า Store เพื่ออัปเดต'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
