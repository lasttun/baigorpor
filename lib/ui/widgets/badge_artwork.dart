import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Bold Geometric Flat badge artwork for the 12 Steam + EdTech achievements.
class BoldGeometricBadge extends StatelessWidget {
  const BoldGeometricBadge({
    super.key,
    required this.badgeId,
    required this.unlocked,
    this.size = 48,
  });

  final String badgeId;
  final bool unlocked;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Opacity(
            opacity: unlocked ? 1.0 : 0.45,
            child: CustomPaint(
              size: Size.square(size),
              painter: _BadgePainter(badgeId: badgeId, unlocked: unlocked),
            ),
          ),
          if (!unlocked)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: size * 0.38,
                height: size * 0.38,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Icon(Icons.lock_rounded, color: Colors.white, size: size * 0.21),
              ),
            ),
        ],
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter({required this.badgeId, required this.unlocked});
  final String badgeId;
  final bool unlocked;

  Color _c(Color vivid, Color muted) => unlocked ? vivid : muted;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final r = s * 0.46;

    final (bg, ring) = switch (badgeId) {
      'meta_baseline' => (const Color(0xFF1E293B), const Color(0xFF10B981)),
      'meta_calibrated' => (const Color(0xFF1E293B), const Color(0xFF10B981)),
      'meta_hyper' => (const Color(0xFF1E293B), const Color(0xFFEF4444)),
      'srs_recall' => (const Color(0xFF3B82F6), const Color(0xFF93C5FD)),
      'srs_spacing' => (const Color(0xFF1E293B), const Color(0xFFF59E0B)),
      'srs_interleave' => (const Color(0xFF1E293B), const Color(0xFF3B82F6)),
      'mast_law' => (const Color(0xFF1E293B), const Color(0xFFF59E0B)),
      'mast_gate' => (const Color(0xFF3B82F6), const Color(0xFF93C5FD)),
      'mast_remediate' => (const Color(0xFF1E293B), const Color(0xFF10B981)),
      'pace_fluency' => (const Color(0xFFEF4444), const Color(0xFFFCA5A5)),
      'pace_eexam' => (const Color(0xFF1E293B), const Color(0xFFF59E0B)),
      _ => (const Color(0xFF1E293B), const Color(0xFFE2E8F0)),
    };

    final bgPaint = Paint()..color = _c(bg, const Color(0xFF475569));
    final ringPaint = Paint()
      ..color = _c(ring, const Color(0xFF94A3B8))
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.065;

    canvas.drawCircle(c, r, bgPaint);
    canvas.drawCircle(c, r, ringPaint);

    final cream = _c(const Color(0xFFFFFBEB), const Color(0xFFE2E8F0));
    final gold = _c(const Color(0xFFFBBF24), const Color(0xFFCBD5E1));
    final amber = _c(const Color(0xFFF59E0B), const Color(0xFF94A3B8));
    final emerald = _c(const Color(0xFF10B981), const Color(0xFFCBD5E1));
    final sky = _c(const Color(0xFF60A5FA), const Color(0xFFCBD5E1));
    final coral = _c(const Color(0xFFEF4444), const Color(0xFF94A3B8));
    final slate = _c(const Color(0xFF1E293B), const Color(0xFF475569));

    switch (badgeId) {
      case 'meta_baseline':
        // Sprout leaf + crisp checkmark
        final leaf = Path()
          ..moveTo(s * 0.34, s * 0.56)
          ..quadraticBezierTo(s * 0.36, s * 0.30, s * 0.62, s * 0.28)
          ..quadraticBezierTo(s * 0.60, s * 0.52, s * 0.34, s * 0.56);
        canvas.drawPath(leaf, Paint()..color = emerald);
        final chk = Path()
          ..moveTo(s * 0.28, s * 0.62)
          ..lineTo(s * 0.42, s * 0.74)
          ..lineTo(s * 0.70, s * 0.46);
        canvas.drawPath(
          chk,
          Paint()
            ..color = cream
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.075
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      case 'meta_calibrated':
        // Bold geometric lightning bolt
        final bolt = Path()
          ..moveTo(s * 0.54, s * 0.20)
          ..lineTo(s * 0.32, s * 0.54)
          ..lineTo(s * 0.48, s * 0.54)
          ..lineTo(s * 0.44, s * 0.80)
          ..lineTo(s * 0.68, s * 0.46)
          ..lineTo(s * 0.52, s * 0.46)
          ..close();
        canvas.drawPath(bolt, Paint()..color = gold);
      case 'meta_hyper':
        // Target bullseye + lightning arrow
        canvas.drawCircle(c, s * 0.28, Paint()..color = coral);
        canvas.drawCircle(c, s * 0.18, Paint()..color = cream);
        canvas.drawCircle(c, s * 0.08, Paint()..color = coral);
        final hit = Path()
          ..moveTo(s * 0.72, s * 0.20)
          ..lineTo(s * 0.50, s * 0.48)
          ..lineTo(s * 0.60, s * 0.48)
          ..lineTo(s * 0.52, s * 0.62);
        canvas.drawPath(
          hit,
          Paint()
            ..color = gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.06
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      case 'srs_recall':
        // Cute Bold Geometric Siamese Cat ("น้องวิเชียรมาศ")
        final earL = Path()
          ..moveTo(s * 0.27, s * 0.40)
          ..lineTo(s * 0.33, s * 0.22)
          ..lineTo(s * 0.44, s * 0.35)
          ..close();
        final earR = Path()
          ..moveTo(s * 0.73, s * 0.40)
          ..lineTo(s * 0.67, s * 0.22)
          ..lineTo(s * 0.56, s * 0.35)
          ..close();
        canvas.drawPath(earL, Paint()..color = slate);
        canvas.drawPath(earR, Paint()..color = slate);
        canvas.drawCircle(Offset(s * 0.5, s * 0.54), s * 0.22, Paint()..color = cream);
        canvas.drawOval(Rect.fromCenter(center: Offset(s * 0.5, s * 0.56), width: s * 0.26, height: s * 0.18), Paint()..color = slate);
        canvas.drawCircle(Offset(s * 0.43, s * 0.54), s * 0.032, Paint()..color = sky);
        canvas.drawCircle(Offset(s * 0.57, s * 0.54), s * 0.032, Paint()..color = sky);
      case 'srs_spacing':
        // Geometric flame
        final outer = Path()
          ..moveTo(s * 0.50, s * 0.20)
          ..quadraticBezierTo(s * 0.72, s * 0.38, s * 0.68, s * 0.58)
          ..arcToPoint(Offset(s * 0.32, s * 0.58), radius: Radius.circular(s * 0.18))
          ..quadraticBezierTo(s * 0.32, s * 0.40, s * 0.50, s * 0.20);
        canvas.drawPath(outer, Paint()..color = coral);
        final inner = Path()
          ..moveTo(s * 0.50, s * 0.38)
          ..quadraticBezierTo(s * 0.60, s * 0.48, s * 0.58, s * 0.60)
          ..arcToPoint(Offset(s * 0.42, s * 0.60), radius: Radius.circular(s * 0.08))
          ..quadraticBezierTo(s * 0.42, s * 0.48, s * 0.50, s * 0.38);
        canvas.drawPath(inner, Paint()..color = gold);
      case 'srs_interleave':
        // Isometric cube + emerald upward arrow
        final top = Path()
          ..moveTo(s * 0.50, s * 0.24)
          ..lineTo(s * 0.72, s * 0.36)
          ..lineTo(s * 0.50, s * 0.48)
          ..lineTo(s * 0.28, s * 0.36)
          ..close();
        final left = Path()
          ..moveTo(s * 0.28, s * 0.36)
          ..lineTo(s * 0.50, s * 0.48)
          ..lineTo(s * 0.50, s * 0.72)
          ..lineTo(s * 0.28, s * 0.60)
          ..close();
        final right = Path()
          ..moveTo(s * 0.72, s * 0.36)
          ..lineTo(s * 0.50, s * 0.48)
          ..lineTo(s * 0.50, s * 0.72)
          ..lineTo(s * 0.72, s * 0.60)
          ..close();
        canvas.drawPath(top, Paint()..color = sky);
        canvas.drawPath(left, Paint()..color = _c(const Color(0xFF2563EB), const Color(0xFF64748B)));
        canvas.drawPath(right, Paint()..color = cream);
        final trend = Path()
          ..moveTo(s * 0.30, s * 0.66)
          ..lineTo(s * 0.45, s * 0.54)
          ..lineTo(s * 0.54, s * 0.60)
          ..lineTo(s * 0.70, s * 0.44);
        canvas.drawPath(
          trend,
          Paint()
            ..color = emerald
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.06
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      case 'mast_law':
        // Geometric balance scales
        final lineP = Paint()
          ..color = gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.055
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(s * 0.50, s * 0.24), Offset(s * 0.50, s * 0.72), lineP);
        canvas.drawLine(Offset(s * 0.32, s * 0.34), Offset(s * 0.68, s * 0.34), lineP);
        canvas.drawLine(Offset(s * 0.36, s * 0.72), Offset(s * 0.64, s * 0.72), lineP);
        final panL = Path()
          ..moveTo(s * 0.32, s * 0.34)
          ..lineTo(s * 0.23, s * 0.56)
          ..lineTo(s * 0.41, s * 0.56)
          ..close();
        final panR = Path()
          ..moveTo(s * 0.68, s * 0.34)
          ..lineTo(s * 0.59, s * 0.56)
          ..lineTo(s * 0.77, s * 0.56)
          ..close();
        canvas.drawPath(panL, Paint()..color = amber);
        canvas.drawPath(panR, Paint()..color = amber);
      case 'mast_gate':
        // Speech bubble + 5-point gold star
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.24, s * 0.28, s * 0.52, s * 0.38), Radius.circular(s * 0.09)),
          Paint()..color = cream,
        );
        final tail = Path()
          ..moveTo(s * 0.36, s * 0.65)
          ..lineTo(s * 0.30, s * 0.76)
          ..lineTo(s * 0.48, s * 0.65)
          ..close();
        canvas.drawPath(tail, Paint()..color = cream);
        _drawStar(canvas, Offset(s * 0.50, s * 0.47), s * 0.13, Paint()..color = amber);
      case 'mast_remediate':
        // Ascending growth bars
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.26, s * 0.54, s * 0.11, s * 0.18), Radius.circular(s * 0.03)), Paint()..color = sky);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.44, s * 0.42, s * 0.11, s * 0.30), Radius.circular(s * 0.03)), Paint()..color = amber);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.62, s * 0.28, s * 0.11, s * 0.44), Radius.circular(s * 0.03)), Paint()..color = emerald);
      case 'pace_fluency':
        // Winged stopwatch
        final wingL = Path()
          ..moveTo(s * 0.30, s * 0.46)
          ..lineTo(s * 0.16, s * 0.42)
          ..lineTo(s * 0.28, s * 0.58)
          ..close();
        final wingR = Path()
          ..moveTo(s * 0.70, s * 0.46)
          ..lineTo(s * 0.84, s * 0.42)
          ..lineTo(s * 0.72, s * 0.58)
          ..close();
        canvas.drawPath(wingL, Paint()..color = gold);
        canvas.drawPath(wingR, Paint()..color = gold);
        canvas.drawCircle(Offset(s * 0.50, s * 0.54), s * 0.20, Paint()..color = cream);
        canvas.drawCircle(
          Offset(s * 0.50, s * 0.54),
          s * 0.20,
          Paint()
            ..color = slate
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.045,
        );
        canvas.drawLine(
          Offset(s * 0.50, s * 0.54),
          Offset(s * 0.60, s * 0.44),
          Paint()
            ..color = slate
            ..strokeWidth = s * 0.05
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawRect(Rect.fromLTWH(s * 0.44, s * 0.26, s * 0.12, s * 0.06), Paint()..color = slate);
      case 'pace_eexam':
        // Gold trophy cup + emerald ribbon
        final cup = Path()
          ..moveTo(s * 0.32, s * 0.28)
          ..lineTo(s * 0.68, s * 0.28)
          ..quadraticBezierTo(s * 0.66, s * 0.56, s * 0.50, s * 0.58)
          ..quadraticBezierTo(s * 0.34, s * 0.56, s * 0.32, s * 0.28);
        canvas.drawPath(cup, Paint()..color = gold);
        canvas.drawRect(Rect.fromLTWH(s * 0.45, s * 0.56, s * 0.10, s * 0.12), Paint()..color = amber);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.36, s * 0.68, s * 0.28, s * 0.07), Radius.circular(s * 0.03)), Paint()..color = gold);
        canvas.drawRect(Rect.fromLTWH(s * 0.30, s * 0.60, s * 0.40, s * 0.06), Paint()..color = emerald);
      default:
        // Platinum Crown
        final crown = Path()
          ..moveTo(s * 0.26, s * 0.64)
          ..lineTo(s * 0.30, s * 0.34)
          ..lineTo(s * 0.42, s * 0.48)
          ..lineTo(s * 0.50, s * 0.28)
          ..lineTo(s * 0.58, s * 0.48)
          ..lineTo(s * 0.70, s * 0.34)
          ..lineTo(s * 0.74, s * 0.64)
          ..close();
        canvas.drawPath(crown, Paint()..color = cream);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.26, s * 0.66, s * 0.48, s * 0.07), Radius.circular(s * 0.03)), Paint()..color = gold);
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(center.dx + r * math.cos(angle), center.dy + r * math.sin(angle));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BadgePainter old) => old.badgeId != badgeId || old.unlocked != unlocked;
}
