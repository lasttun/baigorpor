import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/progress.dart';
import '../theme/tokens.dart';

class Stamp extends StatelessWidget {
  const Stamp({super.key, required this.word, this.detail, this.color, this.small = false, this.land = false});

  final String word;
  final String? detail;
  final Color? color;
  final bool small;
  final bool land;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final ink = color ?? k.stamp;
    const angle = -7 * math.pi / 180;
    final box = Container(
      padding: small ? const EdgeInsets.fromLTRB(10, 6, 10, 5) : const EdgeInsets.fromLTRB(16, 10, 16, 8),
      decoration: _DoubleRule(ink, small ? 2.5 : 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          word.toUpperCase(),
          maxLines: 1,
          softWrap: false,
          style: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w700, fontSize: small ? 16 : 32, height: 1, letterSpacing: 1.5, color: ink),
        ),
        if (detail != null) ...[
          SizedBox(height: small ? 3 : 5),
          Text(detail!.toUpperCase(), maxLines: 1, softWrap: false, style: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w700, fontSize: small ? 9 : 11, height: 1, color: ink)),
        ],
      ]),
    );
    return Padding(padding: EdgeInsets.all(small ? 4 : 8), child: Transform.rotate(angle: angle, child: box));
  }
}

class _DoubleRule extends Decoration {
  const _DoubleRule(this.color, this.width);
  final Color color;
  final double width;
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _DoubleRulePainter(color, width);
}

class _DoubleRulePainter extends BoxPainter {
  _DoubleRulePainter(this.color, this.width);
  final Color color;
  final double width;
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final r = offset & cfg.size!;
    final line = width / 3;
    final p = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = line;
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(line / 2), const Radius.circular(6)), p);
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(width - line / 2), const Radius.circular(4)), p);
  }
}

class Seal extends StatelessWidget {
  const Seal({super.key, required this.state, required this.icon, this.color, this.size = 64});
  final SealState state;
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final ink = color ??
        switch (state) {
          SealState.cleared => k.stamp,
          SealState.close => k.action,
          SealState.building => k.inkMuted,
          SealState.notStarted => k.lineControl,
        };
    return SizedBox(
      width: size,
      height: size,
      child: Icon(icon, size: size * .45, color: ink),
    );
  }
}
