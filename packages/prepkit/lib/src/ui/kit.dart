import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../theme/tokens.dart';

enum Tone { neutral, action, pass, flag, miss, stamp }

extension on Tone {
  (Color, Color) colors(PrepTokens k) => switch (this) {
        Tone.neutral => (k.sunken, k.inkMuted),
        Tone.action => (k.actionTint, k.action),
        Tone.pass => (k.passTint, k.pass),
        Tone.flag => (k.flagTint, k.flag),
        Tone.miss => (k.missTint, k.miss),
        Tone.stamp => (k.stampTint, k.stamp),
      };
}

/// Small status pill.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = Tone.neutral, this.icon});
  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final (bg, fg) = tone.colors(k);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
        Flexible(
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: k.fontSans, fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
        ),
      ]),
    );
  }
}

/// Tactile press wrapper providing subtle spring scale-down feedback + haptic click.
class PrepPressable extends StatefulWidget {
  const PrepPressable({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
    this.pressedScale = 0.975,
    this.enableHaptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final double pressedScale;
  final bool enableHaptic;

  @override
  State<PrepPressable> createState() => _PrepPressableState();
}

class _PrepPressableState extends State<PrepPressable> {
  bool _isPressed = false;

  void _setPressed(bool v) {
    if (_isPressed == v) return;
    setState(() => _isPressed = v);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    final radius = widget.borderRadius ?? BorderRadius.circular(PrepTokens.of(context).rLg);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: (!disableAnimations && _isPressed) ? widget.pressedScale : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (widget.enableHaptic) {
              HapticFeedback.selectionClick();
            }
            widget.onTap?.call();
          },
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          borderRadius: radius,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Lightweight staggered reveal animation for Hub sections and cards.
class PrepEntrance extends StatefulWidget {
  const PrepEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 240),
    this.offsetY = 12.0,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<PrepEntrance> createState() => _PrepEntranceState();
}

class _PrepEntranceState extends State<PrepEntrance> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _opacity = curved;
    _slide = Tween<Offset>(begin: Offset(0, widget.offsetY), end: Offset.zero).animate(curved);
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _opacity.value,
        child: Transform.translate(offset: _slide.value, child: child),
      ),
    );
  }
}

class PrepCard extends StatelessWidget {
  const PrepCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.borderColor,
    this.accentColor,
    this.elevated = true,
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;
  final Color? accentColor;
  final bool elevated;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final isDark = k.brightness == Brightness.dark;
    final radius = BorderRadius.circular(k.rLg);
    final material = Material(
      color: color ?? k.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor ?? k.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
    final box = elevated
        ? DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: (accentColor ?? (isDark ? Colors.black : const Color(0xFF0F172A)))
                      .withValues(alpha: isDark ? 0.22 : (accentColor != null ? 0.10 : 0.045)),
                  blurRadius: isDark ? 16 : 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: material,
          )
        : material;
    if (onTap == null) return box;
    return PrepPressable(
      onTap: onTap,
      borderRadius: radius,
      child: box,
    );
  }
}

class Overline extends StatelessWidget {
  const Overline(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, letterSpacing: 0.8));
}

enum ChoiceState { idle, selected, correct, wrong, dimmed, struck }

/// One answer choice: letter badge plus child content, optional strike button.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.letter,
    required this.child,
    this.state = ChoiceState.idle,
    this.onTap,
    this.onToggleStrike,
    this.semanticLabel,
  });
  final String letter;
  final Widget child;
  final ChoiceState state;
  final VoidCallback? onTap;
  final VoidCallback? onToggleStrike;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final (border, bg, badgeBg, badgeFg, trail) = switch (state) {
      ChoiceState.idle => (k.line, k.surface, k.sunken, k.ink, null),
      ChoiceState.selected => (k.action, k.actionTint, k.action, k.onAction, null),
      ChoiceState.correct => (k.pass, k.passTint, k.pass, k.surface, Icons.check_rounded),
      ChoiceState.wrong => (k.miss, k.missTint, k.miss, k.surface, Icons.close_rounded),
      ChoiceState.dimmed => (k.line, k.surface, k.sunken, k.inkMuted, null),
      ChoiceState.struck => (k.line, k.sunken, k.sunken, k.inkMuted, null),
    };
    final isStruck = state == ChoiceState.struck;
    return Semantics(
      button: onTap != null,
      selected: state == ChoiceState.selected,
      label: semanticLabel == null ? null : 'Choice $letter. $semanticLabel',
      excludeSemantics: semanticLabel != null,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Expanded(
            child: Material(
              color: bg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(k.rMd), side: BorderSide(color: border, width: 1.5)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: k.choiceMin),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(k.rSm)),
                        child: Text(letter,
                            style: TextStyle(fontFamily: k.fontMono, fontWeight: FontWeight.w700, fontSize: 13.5, color: badgeFg)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            color: (state == ChoiceState.dimmed || isStruck) ? k.inkMuted : k.ink,
                            fontSize: 15.5,
                            height: 1.5,
                            decoration: isStruck ? TextDecoration.lineThrough : null,
                          ),
                          child: child,
                        ),
                      ),
                      if (trail != null) ...[
                        const SizedBox(width: 8),
                        Icon(trail, color: state == ChoiceState.correct ? k.pass : k.miss, size: 22),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ),
          if (onToggleStrike != null) ...[
            const SizedBox(width: 6),
            SizedBox(
              width: 36,
              child: Material(
                color: isStruck ? k.actionTint : k.sunken,
                borderRadius: BorderRadius.circular(k.rSm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(k.rSm),
                  onTap: onToggleStrike,
                  child: Center(
                    child: Icon(
                      isStruck ? Icons.undo_rounded : Icons.horizontal_rule_rounded,
                      size: 16,
                      color: isStruck ? k.action : k.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
        ),
      ),
    );
  }
}

class MasteryBar extends StatelessWidget {
  const MasteryBar({super.key, required this.value, this.target = .60, this.height = 10});
  final double value;
  final double target;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final color = value >= target ? k.pass : (value >= target - .08 ? k.flag : k.miss);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      return SizedBox(
        height: height + 8,
        child: Stack(alignment: Alignment.centerLeft, children: [
          Container(height: height, decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99))),
          Container(
            width: w * value.clamp(0, 1),
            height: height,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
          ),
          Positioned(left: (w * target - 1).clamp(0.0, math.max(0.0, w - 2)), top: 0, bottom: 0, child: Container(width: 2, color: k.ink)),
        ]),
      );
    });
  }
}

class ReadinessRing extends StatelessWidget {
  const ReadinessRing({super.key, required this.value, this.target = .60, this.size = 120, this.caption = 'readiness'});
  final double? value;
  final double target;
  final double size;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final v = value;
    return Semantics(
      label: v == null ? 'Not measured yet' : 'Readiness ${(v * 100).round()}%, pass line ${(target * 100).round()}%',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v ?? 0, target, k),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(v == null ? '–' : '${(v * 100).round()}%',
                  style: TextStyle(fontFamily: k.fontMono, fontSize: size * .21, fontWeight: FontWeight.w700, color: k.ink)),
              if (caption.isNotEmpty)
                Text(caption, style: TextStyle(fontFamily: k.fontSans, fontSize: 11.5, color: k.inkMuted)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.target, this.k);
  final double v, target;
  final PrepTokens k;
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .11;
    final r = (size.width - stroke) / 2;
    final c = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = k.sunken);
    if (v > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * v, false,
          p..color = v >= target ? k.pass : (v >= target - .07 ? k.flag : k.miss));
    }
    final a = -math.pi / 2 + 2 * math.pi * target;
    final o1 = c + Offset(math.cos(a), math.sin(a)) * (r - stroke * .65);
    final o2 = c + Offset(math.cos(a), math.sin(a)) * (r + stroke * .65);
    canvas.drawLine(o1, o2, Paint()..color = k.ink..strokeWidth = 2..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.target != target || o.k != k;
}

enum CellState { open, answered, current, unavailable }

class QuestionGrid extends StatelessWidget {
  const QuestionGrid({
    super.key,
    required this.count,
    required this.stateOf,
    required this.onTap,
    this.flagged = const {},
    this.inSet = const {},
    this.retired = const {},
  });
  final int count;
  final CellState Function(int n) stateOf;
  final void Function(int n) onTap;
  final Set<int> flagged;
  final Set<int> inSet;
  final Set<int> retired;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (var n = 1; n <= count; n++)
        Builder(builder: (context) {
          final s = stateOf(n);
          final ret = retired.contains(n);
          final cur = s == CellState.current;
          final bg = cur ? k.action : (flagged.contains(n) ? k.flagTint : (s == CellState.answered ? k.actionTint : k.sunken));
          final fg = cur ? k.onAction : (flagged.contains(n) ? k.flag : (s == CellState.answered ? k.action : k.ink));
          final border = flagged.contains(n)
              ? Border.all(color: k.flag, width: 1.8)
              : inSet.contains(n)
                  ? Border.all(color: k.flag.withValues(alpha: .6), width: 1.5)
                  : null;
          return InkWell(
            onTap: s == CellState.unavailable || ret ? null : () => onTap(n),
            borderRadius: BorderRadius.circular(k.rSm),
            child: Container(
              width: 44,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: bg, border: border, borderRadius: BorderRadius.circular(k.rSm)),
              child: Text('$n', style: TextStyle(fontFamily: k.fontMono, fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
            ),
          );
        }),
    ]);
  }
}

class BlockIntro extends StatefulWidget {
  const BlockIntro({super.key, required this.block, this.startExpanded = true});
  final Block block;
  final bool startExpanded;
  @override
  State<BlockIntro> createState() => _BlockIntroState();
}

class _BlockIntroState extends State<BlockIntro> {
  late bool open = widget.startExpanded;
  @override
  void didUpdateWidget(BlockIntro old) {
    super.didUpdateWidget(old);
    if (old.block.id != widget.block.id) open = widget.startExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final b = widget.block;
    final t = Theme.of(context).textTheme;
    final facts = (b.facts ?? '').trim();
    final long = facts.length > 420;
    return PrepCard(
      color: k.paper,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(b.header, style: t.titleSmall?.copyWith(color: k.paperInk)),
          Text('ข้อที่ ${b.first}–${b.last}', style: t.bodySmall?.copyWith(color: k.inkMuted)),
        ]),
        if ((b.note ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: k.flagTint, borderRadius: BorderRadius.circular(k.rSm)),
            child: Text(b.note!, style: t.bodySmall?.copyWith(color: k.flag)),
          ),
        ],
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: open || !long ? double.infinity : 120),
              child: ClipRect(child: Text(facts, style: t.bodyMedium?.copyWith(height: 1.6, color: k.paperInk))),
            ),
          ),
          if (long)
            TextButton(onPressed: () => setState(() => open = !open), child: Text(open ? 'ย่อลง' : 'อ่านบทความเต็ม')),
        ],
      ]),
    );
  }
}

class ReferenceView extends StatelessWidget {
  const ReferenceView({super.key, required this.section, this.highlightPath, this.asOf, this.breadcrumb = 'คลังกฎหมาย ก.พ.'});
  final RefSection section;
  final String? highlightPath;
  final String? asOf;
  final String breadcrumb;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final hp = highlightPath;
    bool hit(String path) {
      if (hp == null || hp.isEmpty) return false;
      return path == hp || path.startsWith(hp);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(breadcrumb, style: t.bodySmall),
      const SizedBox(height: 4),
      Text(section.title, style: t.titleMedium),
      const SizedBox(height: 10),
      for (final (path, text) in section.paragraphs)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            decoration: hit(path) ? BoxDecoration(color: k.highlight, borderRadius: BorderRadius.circular(4)) : null,
            padding: hit(path) ? const EdgeInsets.symmetric(horizontal: 6, vertical: 3) : EdgeInsets.zero,
            child: Text(text, style: t.bodyMedium?.copyWith(height: 1.6, color: hit(path) ? k.onHighlight : k.ink)),
          ),
        ),
      if (asOf != null) Text(asOf!, style: t.bodySmall?.copyWith(fontFamily: k.fontMono)),
    ]);
  }
}
