import 'dart:convert';

import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/services.dart' show AssetBundle;

import 'models.dart';

Map<String, dynamic> _decodeJsonMap(String raw) => jsonDecode(raw) as Map<String, dynamic>;

/// Everything an exam app knows about its exam: items, blocks, exhibits,
/// taxonomy, statutory references and tracked law changes.
class ContentBundle {
  ContentBundle({
    required this.exam,
    required this.lawAsOf,
    required this.items,
    required this.blocks,
    required this.exhibits,
    required this.taxonomy,
    required this.references,
    required this.alerts,
    this.freeSample = const [],
  }) : byId = {for (final i in items) i.id: i};

  final String exam;
  final DateTime lawAsOf;
  final List<Item> items;
  final Map<String, Item> byId;
  final Map<String, Block> blocks;
  final Map<String, Exhibit> exhibits;
  final Taxonomy taxonomy;
  final Map<String, RefSection> references;
  final List<LawAlert> alerts;
  final List<String> freeSample;

  Iterable<Item> get active => items.where((i) => i.isActive);

  List<String> get sittings {
    final s = items.map((i) => i.sitting).toSet().toList()..sort();
    return s.reversed.toList();
  }

  List<Item> itemsOfSitting(String sitting) =>
      items.where((i) => i.sitting == sitting).toList()..sort((a, b) => a.number.compareTo(b.number));

  static final _cfr = RegExp(r'19\s*CFR\s*(\d+\.\d+[a-z]?)((?:\([a-zA-Z0-9]+\))*)');

  /// Extracts section keys from an item's citations. Supports both 19 CFR
  /// references and generic/Thai law IDs (matched verbatim or before ':').
  static List<(String, String)> citedSections(Item item) {
    final out = <(String, String)>[];
    for (final c in item.citations) {
      final matches = _cfr.allMatches(c).toList();
      if (matches.isNotEmpty) {
        for (final m in matches) {
          out.add((m.group(1)!, m.group(2) ?? ''));
        }
      } else {
        final parts = c.split(':');
        out.add((parts.first.trim(), parts.length > 1 ? parts.sublist(1).join(':').trim() : ''));
      }
    }
    return out;
  }

  /// Active items whose citations touch any of [sections].
  List<Item> itemsCiting(Iterable<String> sections) {
    final want = sections.toSet();
    return active
        .where((i) =>
            citedSections(i).any((c) => want.contains(c.$1)) ||
            i.citations.any((c) => want.any((w) => c.contains(w))))
        .toList();
  }

  /// Loads `<base>/bank.json`, `blocks.json`, `exhibits.json`, `taxonomy.json`,
  /// `references.json` (falling back to `cfr.json`), and `alerts.json`.
  static Future<ContentBundle> load(AssetBundle assets, {String base = 'assets/content'}) async {
    Future<Map<String, dynamic>> read(String name) async {
      try {
        final raw = await assets.loadString('$base/$name');
        // Offload multi-MB JSON decoding to a background isolate on native platforms
        // to keep the UI thread smooth during app boot.
        if (!kIsWeb && raw.length > 250000) {
          return await compute(_decodeJsonMap, raw);
        }
        return jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        return <String, dynamic>{};
      }
    }

    final r = await Future.wait([
      read('bank.json'),
      read('blocks.json'),
      read('exhibits.json'),
      read('taxonomy.json'),
      read('references.json'),
      read('alerts.json'),
    ]);
    final refs = r[4].isNotEmpty ? r[4] : await read('cfr.json');
    return ContentBundle.fromJson(
      bank: r[0],
      blocks: r[1],
      exhibits: r[2],
      taxonomy: r[3],
      references: refs,
      alerts: r[5],
    );
  }

  factory ContentBundle.fromJson({
    required Map<String, dynamic> bank,
    required Map<String, dynamic> blocks,
    required Map<String, dynamic> exhibits,
    required Map<String, dynamic> taxonomy,
    Map<String, dynamic> references = const {},
    Map<String, dynamic> cfr = const {},
    Map<String, dynamic> alerts = const {},
  }) {
    final schema = bank['schema'];
    if (schema != 1) {
      throw FormatException('Unsupported content schema: $schema (this prepkit reads schema 1)');
    }
    final refSource = references.isNotEmpty ? references : cfr;
    final refs = <String, RefSection>{};
    (refSource['sections'] as Map? ?? {}).forEach((k, v) {
      final m = v as Map;
      refs[k as String] = RefSection(
        id: k,
        title: m['title'] as String,
        paragraphs: [for (final p in m['paras'] as List) ((p as List)[0] as String, p[1] as String)],
      );
    });
    return ContentBundle(
      exam: bank['exam'] as String,
      lawAsOf: DateTime.parse(bank['law_as_of'] as String),
      items: [for (final j in bank['items'] as List) Item.fromJson(j as Map<String, dynamic>)],
      blocks: {
        for (final j in blocks['blocks'] as List? ?? const [])
          (j as Map)['id'] as String: Block.fromJson(j as Map<String, dynamic>),
      },
      exhibits: {
        for (final j in exhibits['exhibits'] as List? ?? const [])
          (j as Map)['exhibit_id'] as String: Exhibit.fromJson(j as Map<String, dynamic>),
      },
      taxonomy: Taxonomy.fromJson(taxonomy),
      references: refs,
      alerts: [for (final j in alerts['alerts'] as List? ?? const []) LawAlert.fromJson(j as Map<String, dynamic>)],
      freeSample: (bank['free_sample'] as List? ?? const []).cast<String>(),
    );
  }

  static List<LawAlert>? parseAlerts(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map || j['schema'] != 1 || j['alerts'] is! List) return null;
      final out = <LawAlert>[];
      for (final a in j['alerts'] as List) {
        try {
          out.add(LawAlert.fromJson(a as Map<String, dynamic>));
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  List<LawAlert> alertsWith(Iterable<LawAlert> extra) {
    final byId = {for (final a in alerts) a.id: a};
    for (final a in extra) {
      byId[a.id] = a;
    }
    return byId.values.toList();
  }

  /// Problems that must block a release. Empty when the bank is sound.
  List<String> validate() {
    final p = <String>[];
    for (final i in items) {
      final letters = i.choices.map((c) => c.letter).toSet();
      if (i.stem.trim().isEmpty) p.add('${i.id}: empty stem');
      if (i.choices.length < 2) p.add('${i.id}: fewer than two choices');
      for (final k in i.key) {
        if (!letters.contains(k)) p.add('${i.id}: key $k is not a choice');
      }
      if (i.isActive) {
        for (final l in letters) {
          if ((i.rationales[l] ?? '').trim().isEmpty) p.add('${i.id}: no rationale for $l');
        }
        if (i.citations.isEmpty) p.add('${i.id}: no citation');
      } else if ((i.reviewReason ?? '').trim().isEmpty) {
        p.add('${i.id}: ${i.status.name} without a reason');
      }
      if (i.blockId != null && !blocks.containsKey(i.blockId)) p.add('${i.id}: missing block ${i.blockId}');
      for (final e in [...i.exhibitIds, ...i.choices.map((c) => c.exhibitId).whereType<String>()]) {
        if (!exhibits.containsKey(e)) p.add('${i.id}: missing exhibit $e');
      }
      for (final m in i.misconceptions.values) {
        if (!taxonomy.misconceptions.containsKey(m)) p.add('${i.id}: unknown misconception $m');
      }
      for (final m in i.patterns.values) {
        if (!taxonomy.patterns.containsKey(m)) p.add('${i.id}: unknown pattern $m');
      }
    }
    for (final b in blocks.values) {
      for (final e in b.exhibitIds) {
        if (!exhibits.containsKey(e)) p.add('${b.id}: missing exhibit $e');
      }
    }
    return p;
  }
}
