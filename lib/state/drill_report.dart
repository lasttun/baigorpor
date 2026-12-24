import 'package:prepkit/prepkit.dart';

/// Breakdown of one topic/cluster within a finished Drill session.
class DrillTopicBreakdown {
  const DrillTopicBreakdown({
    required this.key,
    required this.label,
    required this.category,
    required this.answered,
    required this.correct,
    required this.totalSeconds,
    this.studyTip,
  });

  final String key;
  final String label;
  final String category;
  final int answered;
  final int correct;
  final int totalSeconds;
  final String? studyTip;

  double get accuracy => answered == 0 ? 0.0 : correct / answered;
  int get accuracyPct => (accuracy * 100).round();
  double get avgSeconds => answered == 0 ? 0.0 : totalSeconds / answered;
}

/// Review entry for a single answered question in a Drill session.
class DrillItemReview {
  const DrillItemReview({
    required this.index,
    required this.item,
    required this.pickedLetter,
    required this.isCorrect,
    required this.seconds,
    this.confidence,
    this.misconceptionTitle,
    this.misconceptionFix,
  });

  final int index;
  final Item item;
  final String pickedLetter;
  final bool isCorrect;
  final int seconds;
  final Confidence? confidence;
  final String? misconceptionTitle;
  final String? misconceptionFix;
}

/// Actionable full-page summary produced when a Drill session finishes.
class DrillSessionReport {
  const DrillSessionReport({
    required this.title,
    required this.scopeLabel,
    required this.targetCount,
    required this.answeredCount,
    required this.correctCount,
    required this.maxStreak,
    required this.isNewStreakRecord,
    required this.totalSeconds,
    required this.xpEarned,
    required this.hypercorrectionCount,
    required this.luckyGuessCount,
    required this.slowCount,
    required this.topicBreakdowns,
    required this.reviews,
    this.scopeCategory,
    this.scopeCluster,
  });

  final String title;
  final String scopeLabel;
  final String? scopeCategory;
  final String? scopeCluster;
  final int targetCount;
  final int answeredCount;
  final int correctCount;
  final int maxStreak;
  final bool isNewStreakRecord;
  final int totalSeconds;
  final int xpEarned;
  final int hypercorrectionCount;
  final int luckyGuessCount;
  final int slowCount;
  final List<DrillTopicBreakdown> topicBreakdowns;
  final List<DrillItemReview> reviews;

  double get accuracy => answeredCount == 0 ? 0.0 : correctCount / answeredCount;
  int get accuracyPct => (accuracy * 100).round();
  int get avgSeconds => answeredCount == 0 ? 0 : (totalSeconds / answeredCount).round();
  bool get hasWeakTopic => weakestTopic != null && weakestTopic!.accuracy < 0.8;

  DrillTopicBreakdown? get weakestTopic {
    if (topicBreakdowns.isEmpty) return null;
    final candidates = topicBreakdowns.where((b) => b.accuracy < 0.8).toList();
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.accuracy.compareTo(b.accuracy));
    return candidates.first;
  }

  DrillTopicBreakdown? get strongestTopic {
    if (topicBreakdowns.isEmpty) return null;
    final sorted = [...topicBreakdowns]..sort((a, b) => b.accuracy.compareTo(a.accuracy));
    return sorted.first.accuracy >= 0.6 ? sorted.first : null;
  }

  List<Item> get wrongItems => [
        for (final r in reviews)
          if (!r.isCorrect) r.item,
      ];

  String get coachHeadline {
    if (answeredCount == 0) return 'ยังไม่มีข้อที่ตอบในรอบนี้';
    if (accuracy >= 0.85 && avgSeconds <= 90) {
      return 'แม่นยำและสปีดดีระดับสนามสอบจริง ก.พ.!';
    }
    if (accuracy >= 0.85) {
      return 'ตอบแม่นมาก ลองเร่งจังหวะต่อข้อให้อีกนิดจะยิ่งแกร่ง';
    }
    if (accuracy >= 0.60) {
      return 'มาถูกทางแล้ว เก็บจุดพลาดอีกนิดก็ทะลุเกณฑ์ผ่าน';
    }
    return 'เจอจุดอ่อนที่ต้องอุดแล้ว ลุยซ่อมเฉพาะจุดด้านล่างได้เลย';
  }

  static DrillSessionReport build({
    required ExamSession session,
    required ContentBundle content,
    required int maxStreak,
    required int previousBestStreak,
    required Map<String, Confidence> confidenceByItemId,
  }) {
    final reviews = <DrillItemReview>[];
    final topicStats = <String, _TopicAcc>{};
    var correct = 0;
    var hypercorrectionCount = 0;
    var luckyGuessCount = 0;
    var slowCount = 0;
    var itemSecondsSum = 0;

    for (var i = 0; i < session.items.length; i++) {
      final item = session.items[i];
      final picked = session.answers[item.id];
      if (picked == null) continue;

      final ok = item.credits(picked);
      if (ok) correct++;
      final sec = session.seconds[item.id] ?? 0;
      itemSecondsSum += sec;
      if (sec > 90) slowCount++;

      final conf = confidenceByItemId[item.id];
      if (!ok && conf == Confidence.sure) hypercorrectionCount++;
      if (ok && conf == Confidence.guess) luckyGuessCount++;

      final misId = !ok ? (item.misconceptions[picked] ?? item.misconceptions.values.firstOrNull) : null;
      final mis = misId == null ? null : content.taxonomy.misconceptions[misId];
      final patId = !ok ? (item.patterns[picked] ?? item.patterns.values.firstOrNull) : null;
      final pat = patId == null ? null : content.taxonomy.patterns[patId];

      final topicKey = item.cluster ?? item.category;
      final topicLabel = content.taxonomy.clusters[item.cluster]?.label ??
          content.taxonomy.categories[item.category] ??
          item.category;
      final tip = mis?.fix ?? pat?.studyTip ?? content.taxonomy.clusters[item.cluster]?.scope;

      final acc = topicStats.putIfAbsent(
        topicKey,
        () => _TopicAcc(key: topicKey, label: topicLabel, category: item.category),
      );
      acc.answered++;
      if (ok) acc.correct++;
      acc.totalSeconds += sec;
      if (!ok && tip != null && tip.trim().isNotEmpty) {
        acc.studyTip ??= tip.trim();
      } else if (acc.studyTip == null && tip != null && tip.trim().isNotEmpty) {
        acc.studyTip = tip.trim();
      }

      reviews.add(
        DrillItemReview(
          index: i + 1,
          item: item,
          pickedLetter: picked,
          isCorrect: ok,
          seconds: sec,
          confidence: conf,
          misconceptionTitle: mis?.title,
          misconceptionFix: mis?.fix,
        ),
      );
    }

    final totalSeconds = session.elapsed.inSeconds > 0 ? session.elapsed.inSeconds : itemSecondsSum;
    final breakdowns = [
      for (final t in topicStats.values)
        DrillTopicBreakdown(
          key: t.key,
          label: t.label,
          category: t.category,
          answered: t.answered,
          correct: t.correct,
          totalSeconds: t.totalSeconds,
          studyTip: t.studyTip,
        ),
    ]..sort((a, b) => a.accuracy.compareTo(b.accuracy));

    final parts = session.id.split(':');
    String? scopeCategory;
    String? scopeCluster;
    String scopeLabel = session.title;
    if (parts.first == 'drill' && parts.length >= 2) {
      final key = parts[1];
      if (content.taxonomy.clusters.containsKey(key)) {
        scopeCluster = key;
        scopeCategory = content.taxonomy.clusters[key]!.family;
        scopeLabel = content.taxonomy.clusters[key]!.label;
      } else if (content.taxonomy.categories.containsKey(key)) {
        scopeCategory = key;
        scopeLabel = content.taxonomy.categories[key]!;
      }
    } else if (parts.first == 'interleaved') {
      scopeLabel = 'คละ 3 หมวด (A1 + A2 + A3)';
    }

    final answered = reviews.length;
    final xpEarned = (correct * 15) + (maxStreak * 5) + (answered >= 10 ? 20 : 0);

    return DrillSessionReport(
      title: session.title,
      scopeLabel: scopeLabel,
      scopeCategory: scopeCategory,
      scopeCluster: scopeCluster,
      targetCount: session.items.length,
      answeredCount: answered,
      correctCount: correct,
      maxStreak: maxStreak,
      isNewStreakRecord: maxStreak > 0 && maxStreak >= previousBestStreak && maxStreak > 1,
      totalSeconds: totalSeconds,
      xpEarned: xpEarned,
      hypercorrectionCount: hypercorrectionCount,
      luckyGuessCount: luckyGuessCount,
      slowCount: slowCount,
      topicBreakdowns: breakdowns,
      reviews: reviews,
    );
  }
}

class _TopicAcc {
  _TopicAcc({required this.key, required this.label, required this.category});
  final String key;
  final String label;
  final String category;
  int answered = 0;
  int correct = 0;
  int totalSeconds = 0;
  String? studyTip;
}
