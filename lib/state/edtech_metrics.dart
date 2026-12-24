import 'dart:math' as math;

import 'package:prepkit/prepkit.dart';

/// Per-confidence bucket accuracy breakdown.
class ConfidenceBucketStats {
  const ConfidenceBucketStats({
    required this.confidence,
    required this.expectedAccuracy,
    required this.total,
    required this.correct,
  });

  final Confidence confidence;
  final double expectedAccuracy;
  final int total;
  final int correct;

  double get accuracy => total == 0 ? 0.0 : correct / total;
  double get calibrationGap => total == 0 ? 0.0 : accuracy - expectedAccuracy;
}

enum CalibrationTendency {
  insufficientData('รอข้อมูลเพิ่ม'),
  wellCalibrated('แม่นยำสมดุล (Well-Calibrated)'),
  overconfident('ระวังมั่นใจเกินจริง (Overconfident)'),
  underconfident('เก่งกว่าที่คิด (Underconfident)');

  const CalibrationTendency(this.label);
  final String label;
}

/// Metacognitive calibration curve + Brier Score calculated from Drill confidence tags.
class CalibrationReport {
  const CalibrationReport({
    required this.buckets,
    required this.totalRated,
    required this.brierScore,
    required this.expectedCalibrationError,
    required this.tendency,
  });

  final List<ConfidenceBucketStats> buckets;
  final int totalRated;
  final double? brierScore;
  final double? expectedCalibrationError;
  final CalibrationTendency tendency;

  static const Map<Confidence, double> _targetProb = {
    Confidence.guess: 0.25,
    Confidence.unsure: 0.55,
    Confidence.sure: 0.90,
  };

  static CalibrationReport analyze(Iterable<Attempt> attempts) {
    final counts = <Confidence, int>{
      Confidence.guess: 0,
      Confidence.unsure: 0,
      Confidence.sure: 0,
    };
    final rights = <Confidence, int>{
      Confidence.guess: 0,
      Confidence.unsure: 0,
      Confidence.sure: 0,
    };

    var rated = 0;
    var brierSum = 0.0;

    for (final a in attempts) {
      final conf = a.confidence;
      if (conf == null) continue;
      rated++;
      counts[conf] = (counts[conf] ?? 0) + 1;
      if (a.correct) rights[conf] = (rights[conf] ?? 0) + 1;
      final p = _targetProb[conf]!;
      final y = a.correct ? 1.0 : 0.0;
      brierSum += math.pow(p - y, 2);
    }

    final buckets = [
      for (final c in Confidence.values)
        ConfidenceBucketStats(
          confidence: c,
          expectedAccuracy: _targetProb[c]!,
          total: counts[c] ?? 0,
          correct: rights[c] ?? 0,
        ),
    ];

    if (rated < 5) {
      return CalibrationReport(
        buckets: buckets,
        totalRated: rated,
        brierScore: rated == 0 ? null : brierSum / rated,
        expectedCalibrationError: null,
        tendency: CalibrationTendency.insufficientData,
      );
    }

    var ece = 0.0;
    var signedBias = 0.0;
    for (final b in buckets) {
      if (b.total == 0) continue;
      final weight = b.total / rated;
      ece += weight * (b.accuracy - b.expectedAccuracy).abs();
      signedBias += weight * (b.expectedAccuracy - b.accuracy);
    }

    final CalibrationTendency tendency;
    if (signedBias > 0.12) {
      tendency = CalibrationTendency.overconfident;
    } else if (signedBias < -0.12) {
      tendency = CalibrationTendency.underconfident;
    } else {
      tendency = CalibrationTendency.wellCalibrated;
    }

    return CalibrationReport(
      buckets: buckets,
      totalRated: rated,
      brierScore: brierSum / rated,
      expectedCalibrationError: ece,
      tendency: tendency,
    );
  }
}

/// Cognitive fluency & slow-correct "Time Trap" detector (> 90 seconds per item).
class FluencyReport {
  const FluencyReport({
    required this.timedCount,
    required this.averageSeconds,
    required this.timeTrapCount,
    required this.slowCorrectItemIds,
  });

  static const int timeTrapThresholdSeconds = 90;

  final int timedCount;
  final int averageSeconds;
  final int timeTrapCount;
  final List<String> slowCorrectItemIds;

  double get fluentRatio => timedCount == 0 ? 1.0 : (timedCount - timeTrapCount) / timedCount;

  static FluencyReport analyze(Iterable<Attempt> attempts) {
    final timed = attempts.where((a) => a.seconds != null).toList();
    if (timed.isEmpty) {
      return const FluencyReport(
        timedCount: 0,
        averageSeconds: 0,
        timeTrapCount: 0,
        slowCorrectItemIds: [],
      );
    }
    var sumSec = 0;
    var traps = 0;
    final slowCorrect = <String>{};
    for (final a in timed) {
      final s = a.seconds!;
      sumSec += s;
      if (s > timeTrapThresholdSeconds) {
        traps++;
        if (a.correct) slowCorrect.add(a.itemId);
      }
    }
    return FluencyReport(
      timedCount: timed.length,
      averageSeconds: (sumSec / timed.length).round(),
      timeTrapCount: traps,
      slowCorrectItemIds: slowCorrect.toList(),
    );
  }
}
