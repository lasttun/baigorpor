import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/wichian_companion.dart';
import 'mascot_evolution_dialog.dart';

/// Tactile speech-bubble companion card on the Home screen where the Clay 3D
/// Wichian Maat mascot encourages the learner with context-aware Thai dialogue.
class WichianSpeechCard extends StatefulWidget {
  const WichianSpeechCard({super.key, required this.state});
  final AppState state;

  @override
  State<WichianSpeechCard> createState() => _WichianSpeechCardState();
}

class _WichianSpeechCardState extends State<WichianSpeechCard> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final quotes = WichianCompanion.playlist(widget.state);
    final quote = quotes[_index % quotes.length];
    final bubbleColor = dark ? const Color(0xFF1A263C) : const Color(0xFFFFFDF7);
    final borderColor = k.stamp.withValues(alpha: dark ? 0.42 : 0.35);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Tooltip(
            message: 'แตะดูพัฒนาการน้องวิเชียร',
            child: InkWell(
              onTap: () => showMascotEvolutionDialog(context, state: widget.state),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: k.surface,
                  border: Border.all(color: const Color(0xFFF59E0B), width: 1.8),
                ),
                child: ClipOval(
                  child: Image.asset(
                    Brand.mascotForRank(widget.state.masteryRank),
                    width: 43,
                    height: 43,
                    fit: BoxFit.cover,
                    cacheWidth: 180,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        // Speech bubble pointer triangle pointing toward mascot
        Padding(
          padding: const EdgeInsets.only(top: 18),
          child: CustomPaint(
            size: const Size(9, 14),
            painter: _BubbleTailPainter(fill: bubbleColor, border: borderColor),
          ),
        ),
        Expanded(
          child: Material(
            color: bubbleColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: borderColor, width: 1.1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _index = (_index + 1) % quotes.length),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'น้องวิเชียร • ${quote.tag}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.labelMedium?.copyWith(
                              color: k.stamp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: k.stampTint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.autorenew_rounded, size: 12, color: k.stamp),
                              const SizedBox(width: 3),
                              Text(
                                'อีกกำลังใจ',
                                style: t.labelSmall?.copyWith(
                                  color: k.stamp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.08),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: Text(
                        quote.message,
                        key: ValueKey<String>(quote.message),
                        style: t.bodyMedium?.copyWith(
                          color: k.ink,
                          height: 1.5,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  const _BubbleTailPainter({required this.fill, required this.border});

  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final fillPath = Path()
      ..moveTo(size.width, 0)
      ..lineTo(0, size.height * 0.5)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(fillPath, Paint()..color = fill);

    final borderPath = Path()
      ..moveTo(size.width, 0)
      ..lineTo(0, size.height * 0.5)
      ..lineTo(size.width, size.height);
    canvas.drawPath(
      borderPath,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_BubbleTailPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.border != border;
}
