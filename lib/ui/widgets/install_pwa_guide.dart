import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import 'pwa_install_helper.dart';

/// One-tap PWA installer for PC & Android browsers, plus clear iOS guidance.
///
/// Automatically hides itself (`SizedBox.shrink()`) once the app is installed
/// or running in standalone mode.
class InstallPwaGuide extends StatefulWidget {
  const InstallPwaGuide({super.key});

  @override
  State<InstallPwaGuide> createState() => _InstallPwaGuideState();
}

class _InstallPwaGuideState extends State<InstallPwaGuide> {
  bool _isVisible = true;
  bool _canPrompt = false;
  bool _isInstalled = false;
  bool _isStandalone = false;
  bool _isIos = false;
  bool _isInApp = false;
  bool _isInstalling = false;

  @override
  void initState() {
    super.initState();
    _syncPwaState();
    subscribePwaInstallChange(_syncPwaState);
  }

  void _syncPwaState() {
    if (!kIsWeb || !mounted) return;
    setState(() {
      _isStandalone = isPwaStandalone();
      _isInstalled = _isStandalone || isPwaInstalled();
      _canPrompt = canPromptPwaInstall();
      _isIos = isMobileIosSafariContext() || defaultTargetPlatform == TargetPlatform.iOS;
      _isInApp = isMobileInAppBrowser();
    });
  }

  Future<void> _handleInstallTap() async {
    if (_isInstalling) return;
    if (_canPrompt) {
      setState(() => _isInstalling = true);
      final outcome = await triggerPwaInstallPrompt();
      if (!mounted) return;
      setState(() {
        _isInstalling = false;
        if (outcome == 'accepted') {
          _isInstalled = true;
          _isVisible = false;
        }
      });
      _syncPwaState();
      if (outcome == 'accepted' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ติดตั้งแอป ${Brand.thaiName} ลงเครื่องเรียบร้อยแล้ว')),
        );
      }
      return;
    }

    if (!mounted) return;
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: k.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          _isInApp
              ? 'เปิดใน Safari หรือ Chrome ก่อนติดตั้ง'
              : _isIos
                  ? 'iPhone / iPad (แอป iOS เร็ว ๆ นี้)'
                  : 'ติดตั้งแอป ${Brand.thaiName} ลง PC / Android',
          style: t.titleMedium,
        ),
        content: Text(
          _isInApp
              ? 'ขณะนี้เปิดผ่านเบราว์เซอร์ภายใน LINE/Facebook ซึ่งยังไม่รองรับการติดตั้ง\n\n'
                  '1. แตะปุ่มเมนู (...)\n'
                  '2. เลือก "เปิดใน Safari / Chrome"\n'
                  '3. กดติดตั้งแอปลงหน้าจอโฮมได้เลย'
              : _isIos
                  ? 'แอป ${Brand.thaiName} บน App Store (iOS) กำลังจะเปิดให้ดาวน์โหลดเร็ว ๆ นี้\n\n'
                      'ระหว่างนี้ใช้งานผ่าน Safari ได้เต็มระบบ:\n'
                      '1. แตะปุ่ม แชร์ (สี่เหลี่ยมลูกศรชี้ขึ้น)\n'
                      '2. เลือก "เพิ่มไปยังหน้าจอโฮม" (Add to Home Screen)'
                  : '1. แตะเมนู 3 จุด (⋮) หรือไอคอนติดตั้งบนแถบ URL ของ Chrome / Edge\n'
                      '2. เลือก "ติดตั้งแอป Baigorpor"\n'
                      '3. กดยืนยัน ไอคอน ${Brand.thaiName} จะอยู่บนหน้าจอทันที',
          style: t.bodyMedium?.copyWith(height: 1.55),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('เข้าใจแล้ว'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb || !_isVisible || _isStandalone || _isInstalled) {
      return const SizedBox.shrink();
    }

    final titleText = _isIos
        ? 'iOS App Store เร็ว ๆ นี้ · เพิ่มลงโฮมได้ทันที'
        : 'ติดตั้งแอป ${Brand.thaiName} ลง PC / Android ผ่านเว็บ';

    final subtitleText = _isInApp
        ? 'เปิดใน Chrome หรือ Safari ก่อนเพื่อติดตั้งลงเครื่อง'
        : _isIos
            ? 'แตะปุ่ม "แชร์" (↑) → "เพิ่มไปยังหน้าจอโฮม" ใช้ระหว่างรอ iOS Store'
            : _canPrompt
                ? 'กดติดตั้งเลยได้ทันที (ไม่ต้องรอสโตร์) · แอป iOS เร็ว ๆ นี้'
                : 'ติดตั้งได้ผ่านเมนู Chrome / Edge · แอป iOS เร็ว ๆ นี้';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF124EB2), Color(0xFF0F2D5C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(Brand.logoBadgeAsset, width: 34, height: 34, fit: BoxFit.cover),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titleText,
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                ),
                Text(
                  subtitleText,
                  style: const TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _isInstalling ? null : _handleInstallTap,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF13294B),
              backgroundColor: const Color(0xFFFBBF24),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text(
              _isInstalling
                  ? 'กำลังติดตั้ง...'
                  : _canPrompt
                      ? 'ติดตั้ง'
                      : 'วิธีติดตั้ง',
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'ซ่อน',
            onPressed: () => setState(() => _isVisible = false),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
          ),
        ],
      ),
    );
  }
}
