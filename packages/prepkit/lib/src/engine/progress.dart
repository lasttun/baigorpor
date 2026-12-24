import 'dart:convert';
import 'dart:math' as math;

import '../content/bundle.dart';
import '../content/models.dart';
import 'session.dart';

/// How sure the learner said they were before seeing feedback.
enum Confidence { guess, unsure, sure }

/// One answered question.
class Attempt {
  Attempt({
    required this.itemId,
    required this.letter,
    required this.correct,
    required this.at,
    required this.mode,
    this.confidence,
    this.seconds,
    String? id,
  }) : id = id ?? legacyId(itemId, letter, at);

  final String id;
  final String itemId;
  final String letter;
  final bool correct;
  final DateTime at;
  final String mode;
  final Confidence? confidence;
  final int? seconds;

  bool get confidentMiss => !correct && confidence == Confidence.sure;

  static String newId(String device, DateTime at, int seq) =>
      '$device-${at.millisecondsSinceEpoch.toRadixString(36)}-${seq.toRadixString(36)}';

  static String legacyId(String itemId, String letter, DateTime at) =>
      'x-$itemId-${at.toUtc().microsecondsSinceEpoch.toRadixString(36)}-$letter';

  Map<String, dynamic> toJson() => {
        'id': id,
        'i': itemId,
        'l': letter,
        'c': correct,
        't': at.toIso8601String(),
        'm': mode,
        if (confidence != null) 'k': confidence!.name,
        if (seconds != null) 's': seconds,
      };

  factory Attempt.fromJson(Map<String, dynamic> j) => Attempt(
        itemId: j['i'] as String,
        letter: j['l'] as String,
        correct: j['c'] as bool,
        at: DateTime.parse(j['t'] as String),
        mode: j['m'] as String? ?? 'drill',
        confidence: Confidence.values.asNameMap()[j['k']],
        seconds: (j['s'] as num?)?.toInt(),
        id: j['id'] as String?,
      );
}

List<Attempt> mergeAttemptsLists(Iterable<Attempt> a, Iterable<Attempt> b) {
  final byId = <String, Attempt>{};
  for (final x in [...a, ...b]) {
    byId.putIfAbsent(x.id, () => x);
  }
  return byId.values.toList()..sort((x, y) => x.at.compareTo(y.at));
}

abstract class ProgressStore {
  Future<List<Attempt>> loadAttempts();
  Future<void> saveAttempts(List<Attempt> attempts);
  Future<Map<String, dynamic>?> loadDraft();
  Future<void> saveDraft(Map<String, dynamic>? draft);
  Future<List<ExamResult>> loadResults();
  Future<void> saveResults(List<ExamResult> results);
  Future<Map<String, dynamic>?> loadMap(String name);
  Future<void> saveMap(String name, Map<String, dynamic> value);
}

class MemoryProgressStore implements ProgressStore {
  List<Attempt> _a = [];
  Map<String, dynamic>? _d;
  List<ExamResult> _r = [];
  @override
  Future<List<Attempt>> loadAttempts() async => List.of(_a);
  @override
  Future<void> saveAttempts(List<Attempt> attempts) async => _a = List.of(attempts);
  @override
  Future<Map<String, dynamic>?> loadDraft() async => _d;
  @override
  Future<void> saveDraft(Map<String, dynamic>? draft) async => _d = draft;
  @override
  Future<List<ExamResult>> loadResults() async => List.of(_r);
  @override
  Future<void> saveResults(List<ExamResult> results) async => _r = List.of(results);
  final Map<String, Map<String, dynamic>> _m = {};
  @override
  Future<Map<String, dynamic>?> loadMap(String name) async => _m[name];
  @override
  Future<void> saveMap(String name, Map<String, dynamic> value) async => _m[name] = Map.of(value);
}

String encodeAttempts(List<Attempt> a) => jsonEncode([for (final x in a) x.toJson()]);
List<Attempt> decodeAttempts(String? s) {
  if (s == null || s.isEmpty) return [];
  try {
    return [for (final j in jsonDecode(s) as List) Attempt.fromJson(j as Map<String, dynamic>)];
  } catch (_) {
    return [];
  }
}

enum SealState { notStarted, building, close, cleared }

class ClusterEstimate {
  const ClusterEstimate({
    required this.cluster,
    required this.mean,
    required this.seen,
    required this.correct,
    this.weight = 0,
    this.priorStrength = 4,
  });
  final Cluster cluster;
  final double mean;
  final int seen;
  final int correct;
  final double weight;
  final double priorStrength;

  double get _sd => math.sqrt(mean * (1 - mean) / (weight + priorStrength + 1));
  double get low => (mean - 1.2816 * _sd).clamp(0, 1).toDouble();
  double get high => (mean + 1.2816 * _sd).clamp(0, 1).toDouble();
}

enum ClusterStatus { notEnough, weak, building, strong }

class PatternAlert {
  const PatternAlert({required this.pattern, required this.observed, required this.expected, required this.z});
  final ErrorPattern pattern;
  final int observed;
  final double expected;
  final double z;
  double get ratio => expected == 0 ? double.infinity : observed / expected;
}

/// Learner model with multi-gate track support (e.g. OCSC Bachelor vs Master).
class Progress {
  Progress(this.content, List<Attempt> attempts) : attempts = List.unmodifiable(attempts);
  final ContentBundle content;
  final List<Attempt> attempts;

  final _memo = <String, Object?>{};
  T _m<T>(String key, T Function() compute) => _memo.containsKey(key) ? _memo[key] as T : _memo[key] = compute();

  Map<String, dynamic> get _cfg => content.taxonomy.diagnosis;
  double get _priorMean => ((_cfg['prior'] as Map?)?['mean'] as num?)?.toDouble() ?? 0.6;
  double get _priorStrength => ((_cfg['prior'] as Map?)?['strength'] as num?)?.toDouble() ?? 4;
  double get _halfLife => (_cfg['recency_half_life_days'] as num?)?.toDouble() ?? 45;
  double get passMark => (_cfg['pass_mark'] as num?)?.toDouble() ?? 0.75;

  /// Returns the required passing threshold for [category] on [track]
  /// (falling back to taxonomy `pass_marks` then global `pass_mark`).
  double passMarkFor(String category, {String? track}) {
    final tKey = track ?? content.taxonomy.defaultTrack;
    final t = tKey == null ? null : content.taxonomy.tracks[tKey];
    if (t != null && t.passMarks.containsKey(category)) {
      return t.passMarks[category]!;
    }
    return content.taxonomy.passMarks[category] ?? passMark;
  }

  /// Map of category -> passMark for [track].
  Map<String, double> passMarks({String? track}) => {
        for (final c in content.taxonomy.categories.keys) c: passMarkFor(c, track: track),
      };

  Map<String, Attempt> get latest => _m('latest', () {
        final m = <String, Attempt>{};
        for (final a in attempts) {
          final p = m[a.itemId];
          if (p == null || a.at.isAfter(p.at)) m[a.itemId] = a;
        }
        return Map.unmodifiable(m);
      });

  List<ClusterEstimate> clusters({DateTime? now}) =>
      now == null ? _m('clusters', () => List.unmodifiable(_clusters(DateTime.now()))) : _clusters(now);

  List<ClusterEstimate> _clusters(DateTime t) {
    final sums = <String, (double, double, int, int)>{};
    for (final a in attempts) {
      final i = content.byId[a.itemId];
      if (i == null || !i.isActive || i.cluster == null) continue;
      final age = t.difference(a.at).inHours / 24.0;
      final w = math.pow(0.5, age / _halfLife).toDouble();
      final s = sums[i.cluster!] ?? (0, 0, 0, 0);
      sums[i.cluster!] = (s.$1 + w * (a.correct ? 1 : 0), s.$2 + w, s.$3 + 1, s.$4 + (a.correct ? 1 : 0));
    }
    return [
      for (final c in content.taxonomy.clusters.values)
        ClusterEstimate(
          cluster: c,
          mean: ((sums[c.id]?.$1 ?? 0) + _priorMean * _priorStrength) / ((sums[c.id]?.$2 ?? 0) + _priorStrength),
          seen: sums[c.id]?.$3 ?? 0,
          correct: sums[c.id]?.$4 ?? 0,
          weight: sums[c.id]?.$2 ?? 0,
          priorStrength: _priorStrength,
        ),
    ];
  }

  double? readiness({int minAnswered = 20}) => _m('readiness$minAnswered', () => _readiness(minAnswered));

  double? _readiness(int minAnswered) {
    if (latest.length < minAnswered) return null;
    double num = 0, den = 0;
    for (final e in clusters()) {
      num += e.mean * e.cluster.examWeight;
      den += e.cluster.examWeight;
    }
    return den == 0 ? null : num / den;
  }

  (double, double, double)? readinessRange({int minAnswered = 20, double z = 1.2816}) =>
      _m('range$minAnswered/$z', () => _readinessRange(minAnswered, z));

  (double, double, double)? _readinessRange(int minAnswered, double z) {
    final mid = readiness(minAnswered: minAnswered);
    if (mid == null) return null;
    final t = DateTime.now();
    final w = <String, double>{};
    for (final a in attempts) {
      final i = content.byId[a.itemId];
      if (i == null || !i.isActive || i.cluster == null) continue;
      final age = t.difference(a.at).inHours / 24.0;
      w[i.cluster!] = (w[i.cluster!] ?? 0) + math.pow(0.5, age / _halfLife).toDouble();
    }
    double v = 0, den = 0;
    for (final e in clusters()) {
      final n = (w[e.cluster.id] ?? 0) + _priorStrength;
      v += math.pow(e.cluster.examWeight, 2) * e.mean * (1 - e.mean) / (n + 1);
      den += e.cluster.examWeight;
    }
    final sd = den == 0 ? 0.0 : math.sqrt(v) / den;
    return ((mid - z * sd).clamp(0.0, 1.0), mid, (mid + z * sd).clamp(0.0, 1.0));
  }

  double? readinessAt(DateTime when) => Progress(content, [
        for (final a in attempts)
          if (a.at.isBefore(when)) a,
      ]).readiness();

  Map<String, (int, int)> answeredByCategory() => _m('answeredByCategory', _answeredByCategory);

  Map<String, (int, int)> _answeredByCategory() {
    final out = <String, (int, int)>{};
    for (final a in latest.values) {
      final i = content.byId[a.itemId];
      if (i == null || !i.isActive) continue;
      final c = out[i.category] ?? (0, 0);
      out[i.category] = (c.$1 + 1, c.$2 + (a.correct ? 1 : 0));
    }
    return out;
  }

  /// Seal state for each category, using per-category pass marks for [track].
  Map<String, SealState> seals({String? track, int minAnswered = 15, double closeMargin = .07}) {
    final by = byCategory();
    final n = answeredByCategory();
    return {
      for (final c in content.taxonomy.categories.keys)
        c: _sealFor(by[c] ?? 0, n[c]?.$1 ?? 0, passMarkFor(c, track: track), minAnswered, closeMargin),
    };
  }

  SealState _sealFor(double mastery, int seen, double target, int minAnswered, double closeMargin) {
    if (seen == 0) return SealState.notStarted;
    if (mastery >= target && seen >= minAnswered) return SealState.cleared;
    if (mastery >= target - closeMargin) return SealState.close;
    return SealState.building;
  }

  /// True only when EVERY category seal is [SealState.cleared] on [track].
  bool passedAllGates({String? track, int minAnswered = 15}) {
    final s = seals(track: track, minAnswered: minAnswered);
    return s.isNotEmpty && s.values.every((v) => v == SealState.cleared);
  }

  List<Item> confidentMisses() => [
        for (final a in latest.values)
          if (a.confidentMiss && (content.byId[a.itemId]?.isActive ?? false)) content.byId[a.itemId]!,
      ];

  Map<String, double> byCategory({DateTime? now}) =>
      now == null ? _m('byCategory', () => _byCategory(DateTime.now())) : _byCategory(now);

  Map<String, double> _byCategory(DateTime t) {
    final acc = <String, (double, double)>{};
    for (final a in attempts) {
      final i = content.byId[a.itemId];
      if (i == null || !i.isActive) continue;
      final w = math.pow(0.5, t.difference(a.at).inHours / 24.0 / _halfLife).toDouble();
      final s = acc[i.category] ?? (0, 0);
      acc[i.category] = (s.$1 + w * (a.correct ? 1 : 0), s.$2 + w);
    }
    return {
      for (final c in content.taxonomy.categories.keys)
        c: ((acc[c]?.$1 ?? 0) + _priorMean * _priorStrength) / ((acc[c]?.$2 ?? 0) + _priorStrength),
    };
  }

  List<Item> mistakes() => _m(
        'mistakes',
        () => List<Item>.unmodifiable([
          for (final a in latest.values)
            if (!a.correct && (content.byId[a.itemId]?.isActive ?? false)) content.byId[a.itemId]!,
        ]),
      );

  List<Item> mistakeItems({int n = 10}) {
    final l = latest;
    final m = [...mistakes()]
      ..sort((a, b) {
        final c = (l[a.id]!.confidentMiss ? 0 : 1).compareTo(l[b.id]!.confidentMiss ? 0 : 1);
        return c != 0 ? c : l[a.id]!.at.compareTo(l[b.id]!.at);
      });
    return m.take(n).toList();
  }

  List<(ErrorPattern, int)> patternHits() {
    final n = <String, int>{};
    for (final a in latest.values) {
      if (a.correct) continue;
      final p = content.byId[a.itemId]?.patterns[a.letter];
      if (p != null) n[p] = (n[p] ?? 0) + 1;
    }
    final out = [
      for (final e in n.entries)
        if (content.taxonomy.patterns[e.key] != null) (content.taxonomy.patterns[e.key]!, e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return out;
  }

  ClusterStatus status(ClusterEstimate e) {
    final minItems = (_cfg['min_items_per_cluster'] as num?)?.toInt() ?? 10;
    if (e.seen < minItems) return ClusterStatus.notEnough;
    final strong = (_cfg['strong'] as Map?) ?? const {};
    final weak = (_cfg['weak'] as Map?) ?? const {};
    if (e.mean >= ((strong['mean'] as num?) ?? 0.8) && e.low >= ((strong['lower_bound'] as num?) ?? 0.7)) {
      return ClusterStatus.strong;
    }
    if (e.mean <= ((weak['mean'] as num?) ?? 0.65) && e.high <= ((weak['upper_bound'] as num?) ?? 0.72)) {
      return ClusterStatus.weak;
    }
    return ClusterStatus.building;
  }

  List<PatternAlert> patternAlerts() => _m('alerts', () {
        final cfg = (_cfg['pattern_alert'] as Map?) ?? const {};
        final minHits = (cfg['min_hits'] as num?)?.toInt() ?? 4;
        final minRatio = (cfg['ratio'] as num?)?.toDouble() ?? 1.5;
        final minZ = (cfg['min_z'] as num?)?.toDouble() ?? 2.33;
        final skip = ((cfg['no_alert_patterns'] as List?) ?? const []).cast<String>().toSet();
        final obs = <String, int>{};
        final exp = <String, double>{};
        final varr = <String, double>{};
        for (final a in latest.values) {
          if (a.correct) continue;
          final i = content.byId[a.itemId];
          if (i == null || !i.isActive || !i.diagnosisEligible) continue;
          final wrong = [
            for (final e in i.patterns.entries)
              if (!i.key.contains(e.key)) e.value,
          ];
          final kinds = wrong.toSet();
          if (kinds.length < 2 || !i.patterns.containsKey(a.letter)) continue;
          for (final k in kinds) {
            final p = wrong.where((x) => x == k).length / wrong.length;
            exp[k] = (exp[k] ?? 0) + p;
            varr[k] = (varr[k] ?? 0) + p * (1 - p);
          }
          final picked = i.patterns[a.letter]!;
          obs[picked] = (obs[picked] ?? 0) + 1;
        }
        final out = <PatternAlert>[];
        for (final e in obs.entries) {
          final pattern = content.taxonomy.patterns[e.key];
          if (pattern == null || skip.contains(e.key)) continue;
          final ex = exp[e.key] ?? 0;
          final sd = math.sqrt(varr[e.key] ?? 0);
          final z = sd == 0 ? 0.0 : (e.value - ex) / sd;
          if (e.value >= minHits && ex > 0 && e.value / ex >= minRatio && z >= minZ) {
            out.add(PatternAlert(pattern: pattern, observed: e.value, expected: ex, z: z));
          }
        }
        out.sort((a, b) => b.z.compareTo(a.z));
        return List<PatternAlert>.unmodifiable(out);
      });

  List<ClusterEstimate> focus({int n = 3}) {
    final c = clusters().where((e) => e.cluster.examWeight > 0).toList()
      ..sort(
        (a, b) =>
            (a.mean - b.mean) != 0 ? a.mean.compareTo(b.mean) : b.cluster.examWeight.compareTo(a.cluster.examWeight),
      );
    return c.take(n).toList();
  }

  List<Item> drillItems({int n = 10, int seed = 0, List<String>? clusters}) {
    final rnd = math.Random(seed);
    final want = (clusters ?? focus().map((e) => e.cluster.id).toList()).toSet();
    final seen = latest;
    int rank(Item i) {
      final a = seen[i.id];
      if (a == null) return 1;
      if (a.confidentMiss) return 0;
      return a.correct ? 3 : 2;
    }

    final pool = content.active.toList()..shuffle(rnd);
    final inFocus = pool.where((i) => want.contains(i.cluster)).toList()..sort((a, b) => rank(a).compareTo(rank(b)));
    final rest = pool.where((i) => !want.contains(i.cluster)).toList()..sort((a, b) => rank(a).compareTo(rank(b)));
    return [...inFocus, ...rest].take(n).toList();
  }
}

List<Item> diagnosticItems(ContentBundle content, {int n = 10, int seed = 0}) {
  final rnd = math.Random(seed);
  final clusters = content.taxonomy.clusters.values.where((c) => c.examWeight > 0).toList()
    ..sort((a, b) => b.examWeight.compareTo(a.examWeight));
  final recent = content.sittings.take(6).toSet();
  final out = <Item>[];
  for (final c in clusters) {
    if (out.length >= n) break;
    final pool = content.active.where((i) => i.cluster == c.id && i.blockId == null && i.exhibitIds.isEmpty).toList()
      ..shuffle(rnd);
    int rank(Item i) => (i.hasRationales ? 0 : 2) + (recent.contains(i.sitting) ? 0 : 1);
    pool.sort((a, b) => rank(a).compareTo(rank(b)));
    if (pool.isNotEmpty) out.add(pool.first);
  }
  return out;
}

/// Builds a stratified mock exam paper matching the OCSC blueprint across all
/// weighted clusters (not only the 3 top-level categories). Prioritizes unseen
/// items within each cluster, keeps multi-item `blockId` sets atomic, and
/// spills over within the same category first if a cluster runs short.
List<Item> mixedPaper(ContentBundle content, {int n = 100, int seed = 0, int recent = 4, Set<String> seen = const {}}) {
  final rnd = math.Random(seed);
  final active = content.active.toList();
  if (active.isEmpty || n <= 0) return [];

  // Group active items by cluster and category.
  final byCluster = <String, List<Item>>{};
  final byCategory = <String, List<Item>>{};
  final blockItems = <String, List<Item>>{};
  for (final item in active) {
    if (item.cluster != null) {
      (byCluster[item.cluster!] ??= []).add(item);
    }
    (byCategory[item.category] ??= []).add(item);
    if (item.blockId != null) {
      (blockItems[item.blockId!] ??= []).add(item);
    }
  }
  for (final b in blockItems.values) {
    b.sort((a, b) => a.number.compareTo(b.number));
  }

  List<Item> prioritizeUnseen(List<Item> src) {
    final shuffled = src.toList()..shuffle(rnd);
    return [
      ...shuffled.where((i) => !seen.contains(i.id)),
      ...shuffled.where((i) => seen.contains(i.id)),
    ];
  }

  // Allocate exact quotas using Largest Remainder Method.
  Map<String, int> allocate(Map<String, double> weights, int total) {
    final wSum = weights.values.fold(0.0, (a, b) => a + b);
    if (wSum <= 0 || total <= 0) return {};
    final raw = {for (final e in weights.entries) e.key: e.value * total / wSum};
    final take = {for (final e in raw.entries) e.key: e.value.floor()};
    var left = total - take.values.fold(0, (a, b) => a + b);
    final byRemainder = raw.keys.toList()
      ..sort((a, b) => (raw[b]! - take[b]!).compareTo(raw[a]! - take[a]!));
    for (final k in byRemainder) {
      if (left-- <= 0) break;
      take[k] = take[k]! + 1;
    }
    return take;
  }

  final weightedClusters = content.taxonomy.clusters.values
      .where((c) => c.examWeight > 0 && (byCluster[c.id]?.isNotEmpty ?? false))
      .toList();

  final picked = <Item>[];
  final pickedIds = <String>{};
  final usedBlocks = <String>{};

  int pickFromPool(List<Item> pool, int want) {
    var added = 0;
    for (final item in pool) {
      if (added >= want) break;
      if (pickedIds.contains(item.id)) continue;
      if (item.blockId == null) {
        picked.add(item);
        pickedIds.add(item.id);
        added++;
      } else if (usedBlocks.add(item.blockId!)) {
        final set = blockItems[item.blockId!]!;
        if (added + set.length <= want && set.every((x) => !pickedIds.contains(x.id))) {
          for (final x in set) {
            picked.add(x);
            pickedIds.add(x.id);
          }
          added += set.length;
        }
      }
    }
    return added;
  }

  if (weightedClusters.isNotEmpty) {
    // 1. Allocate per-cluster quotas directly from taxonomy exam weights.
    final catWeights = <String, double>{};
    final clustersByCat = <String, List<Cluster>>{};
    for (final c in weightedClusters) {
      catWeights[c.family] = (catWeights[c.family] ?? 0) + c.examWeight;
      (clustersByCat[c.family] ??= []).add(c);
    }

    final catQuota = allocate(catWeights, n);
    final clusterQuota = <String, int>{};
    for (final entry in catQuota.entries) {
      final cls = clustersByCat[entry.key]!;
      final subWeights = {for (final c in cls) c.id: c.examWeight};
      clusterQuota.addAll(allocate(subWeights, entry.value));
    }

    // 2. Pick each cluster's quota (prioritizing unseen items).
    final catAdded = <String, int>{};
    for (final c in weightedClusters) {
      final want = clusterQuota[c.id] ?? 0;
      if (want <= 0) continue;
      final added = pickFromPool(prioritizeUnseen(byCluster[c.id]!), want);
      catAdded[c.family] = (catAdded[c.family] ?? 0) + added;
    }

    // 3. Spill over within the same category first so 50/25/25 stays exact.
    for (final entry in catQuota.entries) {
      final shortfall = entry.value - (catAdded[entry.key] ?? 0);
      if (shortfall > 0 && byCategory[entry.key] != null) {
        final added = pickFromPool(prioritizeUnseen(byCategory[entry.key]!), shortfall);
        catAdded[entry.key] = (catAdded[entry.key] ?? 0) + added;
      }
    }

    // 4. Global fallback only if an entire category lacks items.
    final globalShortfall = n - picked.length;
    if (globalShortfall > 0) {
      pickFromPool(prioritizeUnseen(active), globalShortfall);
    }
  } else {
    // Fallback for custom banks without weighted taxonomy clusters.
    final latestSittings = content.sittings.take(recent).toSet();
    final counts = <String, double>{};
    for (final i in active.where((i) => latestSittings.contains(i.sitting))) {
      counts[i.category] = (counts[i.category] ?? 0) + 1;
    }
    if (counts.isEmpty) return [];
    final catQuota = allocate(counts, n);
    for (final e in catQuota.entries) {
      if (byCategory[e.key] != null) {
        pickFromPool(prioritizeUnseen(byCategory[e.key]!), e.value);
      }
    }
  }

  // Order sections cleanly like a real OCSC booklet: A1 -> A2 -> A3, then cluster order.
  final catOrder = content.taxonomy.categories.keys.toList();
  final clusterOrder = content.taxonomy.clusters.keys.toList();
  int catRank(String c) {
    final idx = catOrder.indexOf(c);
    return idx >= 0 ? idx : catOrder.length;
  }
  int clusterRank(String? c) {
    if (c == null) return clusterOrder.length;
    final idx = clusterOrder.indexOf(c);
    return idx >= 0 ? idx : clusterOrder.length;
  }

  final indexed = picked.indexed.toList()
    ..sort((a, b) {
      final rc = catRank(a.$2.category).compareTo(catRank(b.$2.category));
      if (rc != 0) return rc;
      final rCl = clusterRank(a.$2.cluster).compareTo(clusterRank(b.$2.cluster));
      return rCl != 0 ? rCl : a.$1.compareTo(b.$1);
    });
  return [for (final (_, i) in indexed) i];
}
