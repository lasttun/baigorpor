import 'dart:math' as math;

import '../content/bundle.dart';
import '../content/models.dart';

/// How well the learner recalled a card.
enum Recall { again, hard, good, easy }

/// Spaced-repetition state of one card (SM-2).
class CardState {
  const CardState({required this.due, this.interval = 0, this.ease = 2.5, this.reps = 0, this.lapses = 0});
  final DateTime due;
  final double interval;
  final double ease;
  final int reps;
  final int lapses;

  bool isDue(DateTime now) => !due.isAfter(now);

  CardState next(Recall r, DateTime now) {
    switch (r) {
      case Recall.again:
        return CardState(
          due: now.add(const Duration(minutes: 10)),
          interval: 0,
          ease: math.max(1.3, ease - .2),
          reps: 0,
          lapses: lapses + 1,
        );
      case Recall.hard:
        final i = reps == 0 ? 1.0 : math.max(1.0, interval * 1.2);
        return CardState(due: now.add(_days(i)), interval: i, ease: math.max(1.3, ease - .15), reps: reps + 1, lapses: lapses);
      case Recall.good:
        final i = reps == 0 ? 1.0 : (reps == 1 ? 3.0 : interval * ease);
        return CardState(due: now.add(_days(i)), interval: i, ease: ease, reps: reps + 1, lapses: lapses);
      case Recall.easy:
        final i = reps == 0 ? 4.0 : math.max(4.0, interval * ease * 1.3);
        return CardState(due: now.add(_days(i)), interval: i, ease: ease + .15, reps: reps + 1, lapses: lapses);
    }
  }

  Duration previewGap(Recall r, DateTime now) => next(r, now).due.difference(now);

  static Duration _days(double d) => Duration(minutes: (d * 24 * 60).round());

  Map<String, dynamic> toJson() => {'d': due.toIso8601String(), 'i': interval, 'e': ease, 'r': reps, 'l': lapses};

  factory CardState.fromJson(Map<String, dynamic> j) => CardState(
        due: DateTime.parse(j['d'] as String),
        interval: (j['i'] as num?)?.toDouble() ?? 0,
        ease: (j['e'] as num?)?.toDouble() ?? 2.5,
        reps: j['r'] as int? ?? 0,
        lapses: j['l'] as int? ?? 0,
      );
}

/// A deck of misconception cards: what learners wrongly believe, and the rule.
class MisconceptionDeck {
  MisconceptionDeck(this.content, Map<String, CardState> states) : states = Map.of(states);
  final ContentBundle content;
  final Map<String, CardState> states;

  late final Map<String, int> _useCount = () {
    final n = <String, int>{};
    for (final i in content.active) {
      for (final m in i.misconceptions.values.toSet()) {
        n[m] = (n[m] ?? 0) + 1;
      }
    }
    return n;
  }();

  int questionsFor(String id) => _useCount[id] ?? 0;
  int get size => _useCount.length;
  int get learned => states.length;

  int dueCount(DateTime now) => states.values.where((s) => s.isDue(now)).length;

  List<Misconception> session(
    DateTime now, {
    int newLimit = 10,
    Iterable<String> priority = const [],
    Iterable<String> weakClusters = const [],
  }) {
    final mis = content.taxonomy.misconceptions;
    final due = states.entries.where((e) => e.value.isDue(now) && mis.containsKey(e.key)).toList()
      ..sort((a, b) => a.value.due.compareTo(b.value.due));
    final pri = priority.toList();
    final weak = weakClusters.toList();
    int rank(String id) {
      final p = pri.indexOf(id);
      if (p >= 0) return p;
      final c = mis[id]?.cluster;
      final w = c == null ? -1 : weak.indexOf(c);
      return w >= 0 ? 10000 + w : 20000;
    }

    final fresh = _useCount.keys.where((id) => !states.containsKey(id) && mis.containsKey(id)).toList()
      ..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : questionsFor(b).compareTo(questionsFor(a));
      });
    return [for (final e in due) mis[e.key]!, for (final id in fresh.take(newLimit)) mis[id]!];
  }

  void answer(String id, Recall r, DateTime now) {
    states[id] = (states[id] ?? CardState(due: now)).next(r, now);
  }

  Map<String, dynamic> toJson() => {for (final e in states.entries) e.key: e.value.toJson()};

  static Map<String, CardState> statesFromJson(Map<String, dynamic>? j) => {
        for (final e in (j ?? const {}).entries) e.key: CardState.fromJson(e.value as Map<String, dynamic>),
      };
}
