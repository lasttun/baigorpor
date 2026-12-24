import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

/// Interactive digital scratchpad for math & symbolic-condition problems.
class ScratchpadPanel extends StatefulWidget {
  const ScratchpadPanel({super.key});

  @override
  State<ScratchpadPanel> createState() => _ScratchpadPanelState();
}

class _ScratchpadPanelState extends State<ScratchpadPanel> {
  final List<List<Offset>> _strokes = [];
  List<Offset>? _current;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: k.paper,
        borderRadius: BorderRadius.circular(k.rMd),
        border: Border.all(color: k.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('กระดาษทด', style: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w700, fontSize: 12.5, color: k.paperInk)),
              TextButton(
                onPressed: () => setState(() => _strokes.clear()),
                style: TextButton.styleFrom(minimumSize: const Size(44, 28), padding: const EdgeInsets.symmetric(horizontal: 10)),
                child: const Text('ล้าง'),
              ),
            ],
          ),
          SizedBox(
            height: 130,
            child: GestureDetector(
              onPanStart: (d) => setState(() {
                _current = [d.localPosition];
                _strokes.add(_current!);
              }),
              onPanUpdate: (d) => setState(() => _current?.add(d.localPosition)),
              onPanEnd: (_) => _current = null,
              child: ClipRect(
                child: CustomPaint(
                  painter: _ScratchPainter(_strokes, k.handInk),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScratchPainter extends CustomPainter {
  _ScratchPainter(this.strokes, this.color);
  final List<List<Offset>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = const Color(0xFFCBD5E1);
    for (double x = 8; x < size.width; x += 16) {
      for (double y = 8; y < size.height; y += 16) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }
    final pen = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length < 2) continue;
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (var i = 1; i < s.length; i++) {
        path.lineTo(s[i].dx, s[i].dy);
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_ScratchPainter old) => true;
}
