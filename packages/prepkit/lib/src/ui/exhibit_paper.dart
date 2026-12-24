import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../theme/tokens.dart';

/// Renders a drawn exhibit (form boxes, tables, text, calendars) as paper.
class ExhibitPaper extends StatelessWidget {
  const ExhibitPaper({super.key, required this.exhibit, this.scale = 1, this.minWidth = 480});

  final Exhibit exhibit;
  final double scale;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final d = exhibit.doc;
    final fs = 13.0 * scale;
    final base = TextStyle(fontFamily: k.fontSans, fontSize: fs, color: k.paperInk, height: 1.45);
    final mono = TextStyle(fontFamily: k.fontMono, fontSize: fs, color: k.paperInk, height: 1.4);
    final children = <Widget>[
      if (d['agency'] != null)
        Text('${d['agency']}', textAlign: TextAlign.center, style: base.copyWith(fontSize: fs * .8)),
      if (d['heading'] != null)
        Padding(
          padding: EdgeInsets.only(top: 4 * scale),
          child: Text('${d['heading']}', textAlign: TextAlign.center, style: base.copyWith(fontSize: fs * 1.2, fontWeight: FontWeight.w700)),
        ),
      if (d['subheading'] != null)
        Text('${d['subheading']}', textAlign: TextAlign.center, style: base.copyWith(fontSize: fs * .85)),
      SizedBox(height: 10 * scale),
      for (final s in (d['sections'] as List? ?? const []))
        Padding(
          padding: EdgeInsets.only(bottom: 8 * scale),
          child: _section(context, s as Map<String, dynamic>, base, mono, k),
        ),
    ];
    final sheet = Semantics(
      label: 'Exhibit: ${exhibit.title}',
      child: Container(
        decoration: BoxDecoration(
          color: k.paper,
          borderRadius: BorderRadius.circular(k.rPaper),
          border: Border.all(color: k.line),
        ),
        padding: EdgeInsets.all(14 * scale),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth.isFinite && c.maxWidth < minWidth) {
        return SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(width: minWidth, child: sheet));
      }
      return sheet;
    });
  }

  Widget _section(BuildContext context, Map<String, dynamic> s, TextStyle base, TextStyle mono, PrepTokens k) {
    final border = BorderSide(color: k.paperInk.withValues(alpha: .55), width: 1);
    final label = base.copyWith(fontSize: base.fontSize! * .82, color: k.paperInk.withValues(alpha: .85));
    Widget title() => s['title'] == null
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('${s['title']}', style: base.copyWith(fontWeight: FontWeight.w700)));

    switch (s['kind']) {
      case 'table':
        final head = (s['head'] as List).map((e) => '$e').toList();
        final rows = (s['rows'] as List).cast<List>();
        final n = head.length;
        final flex = List<int>.generate(n, (i) {
          var w = head[i].length + 2;
          for (final r in rows) {
            if (i < r.length) w = math.max(w, '${r[i] ?? ''}'.length + 2);
          }
          return w.clamp(6, 28);
        });
        Widget row(List cells, {bool header = false}) => IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < n; i++)
                  Expanded(
                    flex: flex[i],
                    child: Container(
                      decoration: BoxDecoration(
                        color: header ? k.paperField : null,
                        border: Border(right: border, bottom: border),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                      child: header
                          ? Text('${cells[i]}', style: label.copyWith(fontWeight: FontWeight.w700))
                          : Text(i < cells.length ? '${cells[i] ?? ''}' : '', style: i == 0 ? base : mono),
                    ),
                  ),
              ]),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title(),
          Container(
            decoration: BoxDecoration(border: Border(top: border, left: border)),
            child: Column(children: [row(head, header: true), for (final r in rows) row(r)]),
          ),
          if (s['note'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${s['note']}', style: label)),
        ]);
      case 'text':
        final text = '${s['text'] ?? ''}';
        if (text.isEmpty && s['label'] == null) return const SizedBox.shrink();
        return Container(
          decoration: BoxDecoration(border: Border.all(color: k.paperInk.withValues(alpha: .5))),
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (s['label'] != null) Text('${s['label']}', style: label.copyWith(fontWeight: FontWeight.w700)),
            if (text.isNotEmpty) Text(text, style: base),
          ]),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
