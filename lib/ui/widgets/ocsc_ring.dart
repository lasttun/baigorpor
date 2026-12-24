import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

/// Apple Activity-style ring with an explicit WCAG status badge (`✓` / `!` / `—`)
/// so pass/risk state never relies on color alone.
class OcscRingCard extends StatelessWidget {
  const OcscRingCard({
    super.key,
    required this.title,
    required this.score,
    required this.passMark,
    required this.hasData,
    required this.onTap,
  });

  final String title;
  final double score;
  final double passMark;
  final bool hasData;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final cleared = hasData && score >= passMark;
    final close = hasData && !cleared && score >= passMark - 0.07;
    final Color ringColor = !hasData
        ? k.inkMuted
        : cleared
            ? k.pass
            : (close ? k.flag : k.miss);
    final IconData badgeIcon = !hasData
        ? Icons.remove_rounded
        : cleared
            ? Icons.check_rounded
            : Icons.priority_high_rounded;

    return Semantics(
      button: true,
      label: '$title ${hasData ? "${(score * 100).round()}%" : "ยังไม่วัดระดับ"} เกณฑ์ ${(passMark * 100).round()}%',
      child: Material(
        color: k.surface,
        borderRadius: BorderRadius.circular(k.rLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(k.rLg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(64, 64),
                        painter: _RingPainter(
                          value: hasData ? score : 0,
                          color: ringColor,
                          trackColor: k.sunken,
                        ),
                      ),
                      Text(
                        hasData ? '${(score * 100).round()}%' : '—',
                        style: TextStyle(
                          fontFamily: k.fontMono,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: ringColor,
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: ringColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: k.surface, width: 2),
                          ),
                          child: Icon(badgeIcon, size: 12, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w700, fontSize: 13, color: k.ink),
                ),
                Text(
                  'เป้า ${(passMark * 100).round()}%',
                  style: TextStyle(fontFamily: k.fontMono, fontSize: 11, color: k.inkMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color, required this.trackColor});
  final double value;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.5;
    final r = (size.width - stroke) / 2;
    final c = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = trackColor);
    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * value.clamp(0.0, 1.0),
        false,
        p..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color || old.trackColor != trackColor;
}
