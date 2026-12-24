/// Content schema v1: the shape every exam app's question bank takes.
library;

enum ItemStatus { active, retired, voided }

enum Scoring { single, anyOf, allCredit }

class Choice {
  const Choice({required this.letter, required this.text, this.exhibitId});
  final String letter;
  final String text;

  /// A drawn document used as the choice itself.
  final String? exhibitId;

  factory Choice.fromJson(Map<String, dynamic> j) =>
      Choice(letter: j['k'] as String, text: j['t'] as String? ?? '', exhibitId: j['ex'] as String?);
}

class Item {
  const Item({
    required this.id,
    required this.sitting,
    required this.number,
    required this.category,
    required this.cluster,
    required this.status,
    required this.scoring,
    required this.key,
    required this.stem,
    required this.choices,
    required this.rationales,
    required this.misconceptions,
    required this.patterns,
    required this.citations,
    required this.diagnosisEligible,
    this.blockId,
    this.exhibitIds = const [],
    this.currencyNote,
    this.reviewReason,
    this.targetSeconds,
  });

  final String id;
  final String sitting;
  final int number;
  final String category;
  final String? cluster;
  final ItemStatus status;
  final Scoring scoring;

  /// Letters credited as correct.
  final List<String> key;
  final String stem;
  final List<Choice> choices;

  /// Rationale for every option, keyed by letter.
  final Map<String, String> rationales;

  bool get hasRationales => rationales.isNotEmpty;

  void addRationales(Map<String, String> byLetter) => rationales.addAll(byLetter);

  /// Misconception id behind each wrong option.
  final Map<String, String> misconceptions;

  /// Error-pattern id behind each wrong option.
  final Map<String, String> patterns;
  final List<String> citations;
  final bool diagnosisEligible;
  final String? blockId;
  final List<String> exhibitIds;

  /// What changed since the exam was given, when the key still stands.
  final String? currencyNote;

  /// Why a retired or voided item was taken out of scoring.
  final String? reviewReason;

  /// Expected pacing target in seconds for this item, when specified.
  final int? targetSeconds;

  bool get isActive => status == ItemStatus.active;

  bool credits(String? letter) {
    if (letter == null) return false;
    return switch (scoring) {
      Scoring.allCredit => true,
      _ => key.contains(letter),
    };
  }

  factory Item.fromJson(Map<String, dynamic> j) => Item(
        id: j['id'] as String,
        sitting: j['sitting'] as String,
        number: j['n'] as int,
        category: j['cat'] as String,
        cluster: j['cluster'] as String?,
        status: ItemStatus.values.byName(j['status'] as String),
        scoring: switch (j['scoring']) {
          'any_of' => Scoring.anyOf,
          'all_credit' => Scoring.allCredit,
          _ => Scoring.single,
        },
        key: (j['key'] as List).cast<String>(),
        stem: j['stem'] as String,
        choices: [for (final c in j['choices'] as List) Choice.fromJson(c as Map<String, dynamic>)],
        rationales: Map<String, String>.of((j['why'] as Map? ?? {}).cast<String, String>()),
        misconceptions: (j['mis'] as Map? ?? {}).cast<String, String>(),
        patterns: (j['pat'] as Map? ?? {}).cast<String, String>(),
        citations: (j['cites'] as List? ?? []).cast<String>(),
        diagnosisEligible: j['diag'] as bool? ?? false,
        blockId: j['block'] as String?,
        exhibitIds: (j['exhibits'] as List? ?? []).cast<String>(),
        currencyNote: j['currency'] as String?,
        reviewReason: j['reason'] as String?,
        targetSeconds: (j['target_sec'] as num?)?.toInt(),
      );
}

class Block {
  const Block({
    required this.id,
    required this.sitting,
    required this.first,
    required this.last,
    required this.itemIds,
    required this.header,
    this.note,
    this.facts,
    this.exhibitIds = const [],
  });
  final String id;
  final String sitting;
  final int first;
  final int last;
  final List<String> itemIds;
  final String header;
  final String? note;
  final String? facts;
  final List<String> exhibitIds;

  factory Block.fromJson(Map<String, dynamic> j) => Block(
        id: j['id'] as String,
        sitting: j['sitting'] as String,
        first: j['first'] as int,
        last: j['last'] as int,
        itemIds: (j['items'] as List).cast<String>(),
        header: j['header'] as String,
        note: j['note'] as String?,
        facts: j['facts'] as String?,
        exhibitIds: (j['exhibits'] as List? ?? []).cast<String>(),
      );
}

/// A drawn document. [doc] keeps the section data that [ExhibitPaper] renders.
class Exhibit {
  const Exhibit({required this.id, required this.type, required this.title, required this.doc});
  final String id;
  final String type;
  final String title;
  final Map<String, dynamic> doc;

  factory Exhibit.fromJson(Map<String, dynamic> j) => Exhibit(
        id: j['exhibit_id'] as String,
        type: j['type'] as String? ?? 'document',
        title: j['title'] as String? ?? '',
        doc: j['doc'] as Map<String, dynamic>,
      );

  String get shortTitle {
    final t = title.split(' – ').first.trim();
    return t.length > 32 ? '${t.substring(0, 30)}…' : t;
  }
}

class Cluster {
  const Cluster({
    required this.id,
    required this.label,
    required this.family,
    required this.examWeight,
    this.scope = '',
    this.sources = '',
  });
  final String id;
  final String label;
  final String family;
  final double examWeight;
  final String scope;
  final String sources;
}

class ErrorPattern {
  const ErrorPattern({required this.id, required this.label, required this.description, required this.studyTip});
  final String id;
  final String label;
  final String description;
  final String studyTip;
}

class Misconception {
  const Misconception({
    required this.id,
    required this.title,
    required this.belief,
    required this.correctRule,
    required this.fix,
    this.pattern,
    this.cluster,
    this.citations = const [],
  });
  final String id;
  final String title;
  final String belief;
  final String correctRule;
  final String fix;
  final String? pattern;
  final String? cluster;
  final List<String> citations;
}

/// Degree or exam track (e.g. OCSC Bachelor 60/50/60 vs Master 65/50/60)
/// with per-category minimum passing marks.
class ExamTrack {
  const ExamTrack({
    required this.id,
    required this.label,
    required this.passMarks,
    this.requireAllCategories = true,
  });

  final String id;
  final String label;
  final Map<String, double> passMarks;
  final bool requireAllCategories;

  factory ExamTrack.fromJson(String id, Map<String, dynamic> j) => ExamTrack(
        id: id,
        label: j['label'] as String? ?? id,
        passMarks: {
          for (final e in (j['pass_marks'] as Map? ?? const {}).entries)
            e.key as String: (e.value as num).toDouble(),
        },
        requireAllCategories: j['require_all_categories'] as bool? ?? true,
      );
}

class Taxonomy {
  const Taxonomy({
    required this.categories,
    required this.clusters,
    required this.patterns,
    required this.misconceptions,
    required this.diagnosis,
    this.passMarks = const {},
    this.tracks = const {},
    this.defaultTrack,
  });

  final Map<String, String> categories;
  final Map<String, Cluster> clusters;
  final Map<String, ErrorPattern> patterns;
  final Map<String, Misconception> misconceptions;
  final Map<String, dynamic> diagnosis;

  /// Optional per-category pass marks when no track override applies.
  final Map<String, double> passMarks;

  /// Optional exam tracks (e.g. `bachelor` vs `master`).
  final Map<String, ExamTrack> tracks;
  final String? defaultTrack;

  factory Taxonomy.fromJson(Map<String, dynamic> j) {
    final clusters = <String, Cluster>{};
    (j['clusters'] as Map? ?? const {}).forEach((k, v) {
      final m = v as Map;
      clusters[k as String] = Cluster(
        id: k,
        label: m['label'] as String,
        family: m['family'] as String,
        examWeight: (m['exam_weight'] as num?)?.toDouble() ?? 0,
        scope: m['scope'] as String? ?? '',
        sources: m['sources'] as String? ?? '',
      );
    });
    final patterns = <String, ErrorPattern>{};
    (j['patterns'] as Map? ?? const {}).forEach((k, v) {
      final m = v as Map;
      patterns[k as String] = ErrorPattern(
        id: k,
        label: m['label'] as String,
        description: m['description'] as String? ?? '',
        studyTip: m['study_tip'] as String? ?? '',
      );
    });
    final mis = <String, Misconception>{};
    (j['misconceptions'] as Map? ?? const {}).forEach((k, v) {
      final m = v as Map;
      mis[k as String] = Misconception(
        id: k,
        title: m['title'] as String? ?? '',
        belief: m['belief'] as String? ?? '',
        correctRule: m['correct_rule'] as String? ?? '',
        fix: m['fix'] as String? ?? '',
        pattern: m['error_pattern'] as String?,
        cluster: m['cluster'] as String?,
        citations: (m['citations'] as List? ?? const []).cast<String>(),
      );
    });
    final diag = (j['diagnosis'] as Map?)?.cast<String, dynamic>() ?? const {};
    final passMarks = <String, double>{
      for (final e in (diag['pass_marks'] as Map? ?? const {}).entries)
        e.key as String: (e.value as num).toDouble(),
    };
    final tracks = <String, ExamTrack>{};
    (j['tracks'] as Map? ?? const {}).forEach((k, v) {
      tracks[k as String] = ExamTrack.fromJson(k, (v as Map).cast<String, dynamic>());
    });
    return Taxonomy(
      categories: (j['categories'] as Map).cast<String, String>(),
      clusters: clusters,
      patterns: patterns,
      misconceptions: mis,
      diagnosis: diag,
      passMarks: passMarks,
      tracks: tracks,
      defaultTrack: j['default_track'] as String?,
    );
  }
}

/// One statutory/regulation section, split into paragraphs keyed by designation.
class RefSection {
  const RefSection({required this.id, required this.title, required this.paragraphs});
  final String id;
  final String title;
  final List<(String, String)> paragraphs;
}

/// A law change the app tracks and shows to learners.
class LawAlert {
  const LawAlert({
    required this.id,
    required this.title,
    required this.summary,
    required this.whatItMeans,
    required this.detected,
    required this.effective,
    required this.sections,
    required this.source,
    this.tags = const [],
    this.proposed = false,
    this.commentsClose,
    this.url,
  });
  final String id;
  final String title;
  final String summary;
  final String whatItMeans;
  final DateTime detected;
  final DateTime? effective;
  final bool proposed;
  final DateTime? commentsClose;
  final String? url;
  final List<String> sections;
  final String source;
  final List<String> tags;

  factory LawAlert.fromJson(Map<String, dynamic> j) => LawAlert(
        id: j['id'] as String,
        title: j['title'] as String,
        summary: j['summary'] as String,
        whatItMeans: j['what_it_means'] as String? ?? '',
        detected: DateTime.parse(j['detected'] as String),
        effective: j['effective'] == null ? null : DateTime.parse(j['effective'] as String),
        proposed: j['proposed'] as bool? ?? false,
        commentsClose: j['comments_close'] == null ? null : DateTime.parse(j['comments_close'] as String),
        url: j['url'] as String?,
        sections: (j['sections'] as List).cast<String>(),
        source: j['source'] as String,
        tags: (j['tags'] as List? ?? []).cast<String>(),
      );
}
