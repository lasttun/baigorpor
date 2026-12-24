import 'package:flutter_math_fork/flutter_math.dart' as fm;
import 'package:material_ui/material_ui.dart';

/// Rich Thai study text supporting inline `$...$` LaTeX math alongside
/// `**bold**`, `*italic*`, and `<u>underline</u>` spans.
class SmartMathText extends StatelessWidget {
  const SmartMathText({
    super.key,
    required this.text,
    this.style,
  });

  final String text;
  final TextStyle? style;

  void _parseMarkdown(String txt, TextStyle base, List<InlineSpan> spans) {
    if (txt.isEmpty) return;
    final uParts = txt.split('<u>');
    for (var j = 0; j < uParts.length; j++) {
      if (j == 0) {
        _parseBoldItalic(uParts[j], base, spans);
      } else {
        final close = uParts[j].split('</u>');
        _parseBoldItalic(close[0], base.copyWith(decoration: TextDecoration.underline), spans);
        if (close.length > 1) {
          _parseBoldItalic(close.sublist(1).join('</u>'), base, spans);
        }
      }
    }
  }

  void _parseBoldItalic(String txt, TextStyle base, List<InlineSpan> spans) {
    if (txt.isEmpty) return;
    final boldParts = txt.split('**');
    for (var j = 0; j < boldParts.length; j++) {
      if (j.isOdd) {
        spans.add(TextSpan(text: boldParts[j], style: base.copyWith(fontWeight: FontWeight.w700)));
      } else {
        final italicParts = boldParts[j].split('*');
        for (var k = 0; k < italicParts.length; k++) {
          if (k.isOdd) {
            spans.add(TextSpan(text: italicParts[k], style: base.copyWith(fontStyle: FontStyle.italic)));
          } else if (italicParts[k].isNotEmpty) {
            spans.add(TextSpan(text: italicParts[k], style: base));
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final effective = style ?? DefaultTextStyle.of(context).style;
    if (!text.contains(r'$') &&
        !text.contains('**') &&
        !text.contains('*') &&
        !text.contains('<u>')) {
      return Text(text, style: effective);
    }

    final spans = <InlineSpan>[];
    final mathRegex = RegExp(r'\$([^\$]+)\$');
    var lastEnd = 0;

    for (final match in mathRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        _parseMarkdown(text.substring(lastEnd, match.start), effective, spans);
      }
      final tex = match.group(1)!;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: fm.Math.tex(
            tex,
            textStyle: effective,
            mathStyle: fm.MathStyle.text,
            onErrorFallback: (_) => Text('\$$tex\$', style: effective),
          ),
        ),
      );
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      _parseMarkdown(text.substring(lastEnd), effective, spans);
    }

    return RichText(text: TextSpan(style: effective, children: spans));
  }
}
