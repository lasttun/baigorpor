import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';
import 'package:share_plus/share_plus.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/ocsc_archetypes.dart';
import 'file_saver.dart';

/// Fixed 9:16 social-story export card matching BaiKru Prep's viral share card,
/// rendered inside a live `RepaintBoundary` for reliable Web/Desktop/Mobile PNG export.
class ResultShareCard extends StatelessWidget {
  const ResultShareCard({
    super.key,
    required this.percentage,
    required this.subtitle,
    required this.archetype,
    required this.byCat,
    this.masteryRank = 1,
    this.displayName,
    this.avatarBytes,
    this.showUserPhoto = true,
  });

  final int percentage;
  final String subtitle;
  final OcscArchetype archetype;
  final Map<String, double> byCat;
  final int masteryRank;
  final String? displayName;
  final Uint8List? avatarBytes;
  final bool showUserPhoto;

  @override
  Widget build(BuildContext context) {
    final accent = archetype.accentColor;
    final rankLabel = OcscArchetype.gradeLabel(percentage / 100.0);
    final hasPhoto = showUserPhoto && avatarBytes != null && avatarBytes!.isNotEmpty;
    final trimmedName = displayName?.trim() ?? '';

    return Container(
      width: 400,
      height: 711,
      decoration: const BoxDecoration(color: Colors.white),
      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -100,
            child: Container(
              width: 420,
              height: 420,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [accent.withValues(alpha: 0.14), Colors.transparent],
                  stops: const [0.0, 0.85],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -90,
            left: -80,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [const Color(0xFFD97706).withValues(alpha: 0.10), Colors.transparent],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'BAIGORPOR • OCSC READINESS',
                  style: TextStyle(
                    fontFamily: Brand.modernFontFamily,
                    color: Colors.grey.shade500,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.8,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    '$rankLabel • ${archetype.badgeLabel}',
                    style: TextStyle(
                      fontFamily: Brand.modernFontFamily,
                      color: accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                if (trimmedName.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    trimmedName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: Brand.modernFontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ],
                const Spacer(),
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: accent.withValues(alpha: 0.35), width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.22),
                            blurRadius: 34,
                            spreadRadius: 4,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: hasPhoto
                          ? CircleAvatar(
                              radius: 64,
                              backgroundImage: MemoryImage(avatarBytes!),
                              backgroundColor: Colors.white,
                            )
                          : CircleAvatar(
                              radius: 66,
                              backgroundImage: AssetImage(Brand.mascotForRank(masteryRank)),
                              backgroundColor: Colors.white,
                            ),
                    ),
                    if (hasPhoto)
                      Positioned(
                        right: -6,
                        bottom: -4,
                        child: Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(color: const Color(0xFFF59E0B), width: 2),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x260F172A),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 23,
                            backgroundImage: AssetImage(Brand.mascotForRank(masteryRank)),
                            backgroundColor: const Color(0xFF122B56),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  '${archetype.iconEmoji} ${archetype.titleTh}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: Brand.modernFontFamily,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: Brand.modernFontFamily,
                    fontSize: 13,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'MASTERY SCORE',
                  style: TextStyle(
                    fontFamily: Brand.modernFontFamily,
                    color: Colors.grey.shade400,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$percentage',
                      style: TextStyle(
                        fontFamily: Brand.modernFontFamily,
                        fontSize: 76,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        height: 1.0,
                      ),
                    ),
                    Text(
                      '%',
                      style: TextStyle(
                        fontFamily: Brand.modernFontFamily,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final (code, label) in const [
                      ('A1', 'คิดวิเคราะห์'),
                      ('A2', 'อังกฤษ'),
                      ('A3', 'กฎหมาย'),
                    ])
                      Column(
                        children: [
                          Text(
                            byCat.containsKey(code)
                                ? '${((byCat[code] ?? 0) * 100).round()}%'
                                : '-',
                            style: const TextStyle(
                              fontFamily: Brand.modernFontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: Brand.modernFontFamily,
                              fontSize: 11.5,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Image.asset(Brand.logoBadgeAsset, width: 18, height: 18, fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Verified by Baigorpor (${Brand.thaiName})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Brand.modernFontFamily,
                          color: Colors.grey.shade600,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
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
    );
  }
}

/// Opens a live 9:16 Result Share Preview dialog with reliable PNG download
/// on Desktop/Web, native OS share on mobile, and summary text copy.
Future<void> shareOcscResultCard(
  BuildContext context, {
  required AppState state,
  required int percentage,
  required String subtitle,
  required Map<String, double> byCat,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _ResultSharePreviewDialog(
      state: state,
      percentage: percentage,
      subtitle: subtitle,
      byCat: byCat,
    ),
  );
}

class _ResultSharePreviewDialog extends StatefulWidget {
  const _ResultSharePreviewDialog({
    required this.state,
    required this.percentage,
    required this.subtitle,
    required this.byCat,
  });

  final AppState state;
  final int percentage;
  final String subtitle;
  final Map<String, double> byCat;

  @override
  State<_ResultSharePreviewDialog> createState() => _ResultSharePreviewDialogState();
}

class _ResultSharePreviewDialogState extends State<_ResultSharePreviewDialog> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _showUserPhoto = true;
  bool _busy = false;
  String? _statusMsg;
  bool _statusIsError = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(AssetImage(Brand.mascotForRank(widget.state.masteryRank)), context);
    precacheImage(const AssetImage(Brand.logoBadgeAsset), context);
    final bytes = widget.state.avatarBytes;
    if (bytes != null && bytes.isNotEmpty) {
      precacheImage(MemoryImage(bytes), context);
    }
  }

  String get _shareText {
    final archetype = OcscArchetype.resolve(widget.state);
    final who = widget.state.currentUser.displayName;
    return 'ผลฝึกเตรียมสอบ ก.พ. ภาค ก. ของ $who: ${widget.percentage}% (${archetype.titleTh}) • ${widget.subtitle} | Baigorpor ใบ ก.พ.';
  }

  Future<Uint8List?> _capturePngBytes() async {
    await WidgetsBinding.instance.endOfFrame;
    final ctx = _boundaryKey.currentContext;
    final renderObj = ctx?.findRenderObject();
    if (renderObj is! RenderRepaintBoundary) return null;
    final image = await renderObj.toImage(pixelRatio: 2.5);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _saveImage() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMsg = null;
      _statusIsError = false;
    });
    try {
      final bytes = await _capturePngBytes();
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _statusMsg = 'ไม่สามารถเรนเดอร์ภาพได้ กรุณาลองอีกครั้ง';
          _statusIsError = true;
        });
        return;
      }
      final fileName = 'baigorpor_result_${widget.percentage}pct.png';
      final result = await savePngToDevice(bytes, fileName);
      if (result.preferOsShareOnMobile) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'image/png', name: fileName)],
            text: _shareText,
          ),
        );
        if (!mounted) return;
        setState(() {
          _busy = false;
          _statusMsg = 'เปิดหน้าต่างบันทึกและแชร์รูปแล้ว';
          _statusIsError = false;
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMsg = result.saved
            ? 'ดาวน์โหลดรูป $fileName ลงเครื่องแล้ว'
            : 'ไม่สามารถบันทึกรูปลงเครื่องได้';
        _statusIsError = !result.saved;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMsg = 'บันทึกรูปไม่สำเร็จ: $e';
        _statusIsError = true;
      });
    }
  }

  Future<void> _shareToApps() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMsg = null;
      _statusIsError = false;
    });
    try {
      final bytes = await _capturePngBytes();
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _statusMsg = 'ไม่สามารถสร้างภาพสำหรับแชร์ได้';
          _statusIsError = true;
        });
        return;
      }
      final fileName = 'baigorpor_result_${widget.percentage}pct.png';
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'image/png', name: fileName)],
            text: _shareText,
          ),
        );
        if (!mounted) return;
        setState(() {
          _busy = false;
          _statusMsg = 'ส่งภาพไปยังหน้าต่างแชร์แล้ว';
          _statusIsError = false;
        });
      } catch (_) {
        // Desktop browsers without Web Share file support: download PNG + copy text cleanly.
        await savePngToDevice(bytes, fileName);
        await Clipboard.setData(ClipboardData(text: _shareText));
        if (!mounted) return;
        setState(() {
          _busy = false;
          _statusMsg = 'เบราว์เซอร์เดสก์ท็อปไม่รองรับ Share โดยตรง จึงดาวน์โหลดภาพและคัดลอกข้อความให้แล้ว';
          _statusIsError = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMsg = 'แชร์ไม่สำเร็จ: $e';
        _statusIsError = true;
      });
    }
  }

  Future<void> _copyText() async {
    try {
      await Clipboard.setData(ClipboardData(text: _shareText));
      if (!mounted) return;
      setState(() {
        _statusMsg = 'คัดลอกข้อความสรุปผลสอบแล้ว';
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMsg = 'ไม่สามารถคัดลอกข้อความได้: $e';
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final state = widget.state;
    final archetype = OcscArchetype.resolve(state);
    final hasPhoto = state.hasCustomAvatar;

    return Dialog(
      backgroundColor: k.surface,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'แชร์การ์ดผลสอบ 9:16',
                      style: t.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'ปิด',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              if (hasPhoto) ...[
                const SizedBox(height: 6),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('รูปฉัน + น้องวิเชียร')),
                    ButtonSegment(value: false, label: Text('น้องวิเชียรล้วน')),
                  ],
                  selected: {_showUserPhoto},
                  onSelectionChanged: (v) => setState(() => _showUserPhoto = v.first),
                ),
              ],
              const SizedBox(height: 12),

              // Live 9:16 Card Preview mounted inside RepaintBoundary
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 255, maxWidth: 155),
                  child: AspectRatio(
                    aspectRatio: 400 / 711,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: k.line),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x180F172A),
                            blurRadius: 20,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: RepaintBoundary(
                          key: _boundaryKey,
                          child: ResultShareCard(
                            percentage: widget.percentage,
                            subtitle: widget.subtitle,
                            archetype: archetype,
                            byCat: widget.byCat,
                            masteryRank: state.masteryRank,
                            displayName: state.currentUser.displayName,
                            avatarBytes: state.avatarBytes,
                            showUserPhoto: _showUserPhoto,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              if (_statusMsg != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: _statusIsError ? k.missTint : k.passTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (_statusIsError ? k.miss : k.pass).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _statusIsError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
                        size: 18,
                        color: _statusIsError ? k.miss : k.pass,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusMsg!,
                          style: t.bodySmall?.copyWith(color: k.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy ? null : _saveImage,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.download_rounded, size: 18),
                label: Text(_busy ? 'กำลังสร้างรูป PNG...' : 'บันทึกรูป PNG ลงเครื่อง'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _shareToApps,
                      icon: const Icon(Icons.ios_share_rounded, size: 16),
                      label: const Text('แชร์ไปแอปอื่น', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _copyText,
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('คัดลอกข้อความ', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
