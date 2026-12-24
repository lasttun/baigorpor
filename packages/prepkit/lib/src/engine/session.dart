import 'package:flutter/foundation.dart';

import '../content/models.dart';

enum SessionMode { exam, drill }

/// One sitting of questions: a mock exam or a drill.
class ExamSession extends ChangeNotifier {
  ExamSession({
    required this.title,
    required this.items,
    required this.mode,
    this.id = '',
    this.timeLimit,
    DateTime? startedAt,
  }) : startedAt = startedAt ?? DateTime.now();

  final String id;
  final String title;
  final List<Item> items;
  final SessionMode mode;
  final Duration? timeLimit;
  final DateTime startedAt;

  final Map<String, String> answers = {};
  final Set<String> flags = {};
  final Set<String> locked = {};
  int index = 0;
  DateTime? finishedAt;

  final Map<String, int> seconds = {};
  final Map<String, int> lookups = {};
  DateTime? _onSince;

  void _bankQuestionTime() {
    final since = _onSince;
    if (since == null || items.isEmpty) return;
    final qid = current.id;
    seconds[qid] = (seconds[qid] ?? 0) + DateTime.now().difference(since).inSeconds;
    _onSince = _resumedAt == null ? null : DateTime.now();
  }

  void noteLookup() {
    if (finished || items.isEmpty) return;
    lookups[current.id] = (lookups[current.id] ?? 0) + 1;
  }

  Duration _banked = Duration.zero;
  DateTime? _resumedAt;

  Item get current => items[index];
  bool get finished => finishedAt != null;
  int get answeredCount => answers.length;

  void start() {
    _resumedAt ??= DateTime.now();
    _onSince ??= DateTime.now();
  }

  void pause() {
    _bankQuestionTime();
    _onSince = null;
    if (_resumedAt != null) {
      _banked += DateTime.now().difference(_resumedAt!);
      _resumedAt = null;
    }
  }

  Duration get elapsed => _banked + (_resumedAt == null ? Duration.zero : DateTime.now().difference(_resumedAt!));

  Duration? get remaining {
    final t = timeLimit;
    if (t == null) return null;
    final r = t - elapsed;
    return r.isNegative ? Duration.zero : r;
  }

  bool get onPace {
    final t = timeLimit;
    if (t == null || items.isEmpty) return true;
    final expected = t.inSeconds * (index / items.length);
    return elapsed.inSeconds <= expected + 60;
  }

  void answer(String letter) {
    if (finished || locked.contains(current.id)) return;
    answers[current.id] = letter;
    notifyListeners();
  }

  void lockCurrent() {
    _bankQuestionTime();
    locked.add(current.id);
    notifyListeners();
  }

  void toggleFlag() {
    flags.contains(current.id) ? flags.remove(current.id) : flags.add(current.id);
    notifyListeners();
  }

  void goTo(int i) {
    if (i < 0 || i >= items.length) return;
    _bankQuestionTime();
    index = i;
    notifyListeners();
  }

  void next() => goTo(index + 1);
  void previous() => goTo(index - 1);

  void finish() {
    pause();
    finishedAt ??= DateTime.now();
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'id': id,
        'title': title,
        'mode': mode.name,
        'items': [for (final i in items) i.id],
        'answers': answers,
        'flags': flags.toList(),
        'index': index,
        'limit': timeLimit?.inSeconds,
        'elapsed': elapsed.inSeconds,
        'sec': seconds,
        'look': lookups,
        'started': startedAt.toIso8601String(),
        'saved': DateTime.now().toIso8601String(),
      };

  static ExamSession? fromJson(Map<String, dynamic> j, Map<String, Item> byId) {
    try {
      final items = [
        for (final id in (j['items'] as List).cast<String>())
          if (byId[id] case final item?) item,
      ];
      if (items.isEmpty) return null;
      final s = ExamSession(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        items: items,
        mode: SessionMode.values.byName(j['mode'] as String? ?? 'exam'),
        timeLimit: j['limit'] == null ? null : Duration(seconds: j['limit'] as int),
        startedAt: DateTime.tryParse(j['started'] as String? ?? ''),
      );
      final ids = items.map((i) => i.id).toSet();
      (j['answers'] as Map? ?? {}).forEach((k, v) {
        if (ids.contains(k)) s.answers[k as String] = v as String;
      });
      s.flags.addAll((j['flags'] as List? ?? []).cast<String>().where(ids.contains));
      s.index = ((j['index'] as int?) ?? 0).clamp(0, items.length - 1);
      s._banked = Duration(seconds: (j['elapsed'] as int?) ?? 0);
      (j['sec'] as Map? ?? {}).forEach((k, v) {
        if (ids.contains(k)) s.seconds[k as String] = v as int;
      });
      (j['look'] as Map? ?? {}).forEach((k, v) {
        if (ids.contains(k)) s.lookups[k as String] = v as int;
      });
      return s;
    } catch (_) {
      return null;
    }
  }

  ExamResult result({int slowSeconds = 180}) {
    _bankQuestionTime();
    final sc = score();
    final slow = scored.where((i) => (seconds[i.id] ?? 0) >= slowSeconds).toList();
    return ExamResult(
      slow: slow.length,
      slowRight: slow.where((i) => i.credits(answers[i.id])).length,
      lookups: lookups.values.fold<int>(0, (a, b) => a + b),
      lookedUp: lookups.length,
      limit: timeLimit,
      id: id,
      title: title,
      correct: sc.correct,
      total: sc.total,
      answered: answeredCount,
      byCategory: sc.byCategory,
      finishedAt: finishedAt ?? DateTime.now(),
      elapsed: elapsed,
    );
  }

  List<Item> get scored => items.where((i) => i.isActive).toList();

  Score score() {
    final byCategory = <String, (int, int)>{};
    var right = 0;
    for (final i in scored) {
      final ok = i.credits(answers[i.id]);
      if (ok) right++;
      final c = byCategory[i.category] ?? (0, 0);
      byCategory[i.category] = (c.$1 + (ok ? 1 : 0), c.$2 + 1);
    }
    return Score(correct: right, total: scored.length, byCategory: byCategory);
  }
}

class Score {
  const Score({required this.correct, required this.total, required this.byCategory});
  final int correct;
  final int total;
  final Map<String, (int, int)> byCategory;

  double get ratio => total == 0 ? 0 : correct / total;
  int get percent => (ratio * 100).round();
  bool passes(double mark) => ratio >= mark;

  /// Evaluates multi-gate exam rules (e.g. OCSC: every tested category must
  /// meet its own threshold).
  bool passesGates(Map<String, double> passMarks, {double fallback = 0.6}) {
    if (byCategory.isEmpty) return false;
    for (final e in byCategory.entries) {
      final (right, count) = e.value;
      if (count == 0) continue;
      final need = passMarks[e.key] ?? fallback;
      if (right / count < need) return false;
    }
    return true;
  }
}

class ExamResult {
  const ExamResult({
    required this.id,
    required this.title,
    required this.correct,
    required this.total,
    required this.answered,
    required this.byCategory,
    required this.finishedAt,
    required this.elapsed,
    this.slow,
    this.slowRight,
    this.lookups,
    this.lookedUp,
    this.limit,
  });
  final String id;
  final String title;
  final int correct;
  final int total;
  final int answered;
  final Map<String, (int, int)> byCategory;
  final DateTime finishedAt;
  final Duration elapsed;
  final int? slow;
  final int? slowRight;
  final int? lookups;
  final int? lookedUp;
  final Duration? limit;

  double get ratio => total == 0 ? 0 : correct / total;
  int get percent => (ratio * 100).round();

  bool passesGates(Map<String, double> passMarks, {double fallback = 0.6}) {
    if (byCategory.isEmpty) return false;
    for (final e in byCategory.entries) {
      final (right, count) = e.value;
      if (count == 0) continue;
      final need = passMarks[e.key] ?? fallback;
      if (right / count < need) return false;
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'c': correct,
        'n': total,
        'a': answered,
        'cat': {for (final e in byCategory.entries) e.key: [e.value.$1, e.value.$2]},
        't': finishedAt.toIso8601String(),
        'e': elapsed.inSeconds,
        if (slow != null) 'slow': slow,
        if (slowRight != null) 'slowR': slowRight,
        if (lookups != null) 'look': lookups,
        if (lookedUp != null) 'lookQ': lookedUp,
        if (limit != null) 'lim': limit!.inSeconds,
      };

  factory ExamResult.fromJson(Map<String, dynamic> j) => ExamResult(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        correct: j['c'] as int,
        total: j['n'] as int,
        answered: j['a'] as int? ?? 0,
        byCategory: {
          for (final e in (j['cat'] as Map? ?? {}).entries)
            e.key as String: ((e.value as List)[0] as int, (e.value as List)[1] as int),
        },
        finishedAt: DateTime.parse(j['t'] as String),
        elapsed: Duration(seconds: j['e'] as int? ?? 0),
        slow: j['slow'] as int?,
        slowRight: j['slowR'] as int?,
        lookups: j['look'] as int?,
        lookedUp: j['lookQ'] as int?,
        limit: j['lim'] == null ? null : Duration(seconds: j['lim'] as int),
      );

  AttemptPattern? pattern(double passMark) {
    if (slow == null || total == 0) return null;
    final unanswered = total - answered;
    final lim = limit;
    if (lim != null && unanswered >= 3 && elapsed >= lim - const Duration(minutes: 1)) return AttemptPattern.outOfTime;
    if (answered < total / 2) return null;
    if (slow! >= (total * .2).ceil() && slowRight! >= (slow! * .7).ceil()) return AttemptPattern.lookupLimited;
    if (lim != null && elapsed.inSeconds < lim.inSeconds * .55 && ratio < passMark) return AttemptPattern.rushed;
    return AttemptPattern.steady;
  }
}

enum AttemptPattern { lookupLimited, outOfTime, rushed, steady }
