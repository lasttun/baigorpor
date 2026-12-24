import 'dart:math' as math;

/// Lightweight AARRR product-funnel telemetry tracker stored locally and synced
/// to `users/{uid}/progress/telemetry` when signed in.
class FunnelTelemetry {
  FunnelTelemetry({
    Map<String, int>? counts,
    this.firstSeenAt,
    this.lastEventAt,
    List<Map<String, dynamic>>? recentEvents,
  })  : counts = Map<String, int>.from(counts ?? const {}),
        recentEvents = List<Map<String, dynamic>>.from(recentEvents ?? const []);

  static const int maxRecentEvents = 30;

  final Map<String, int> counts;
  DateTime? firstSeenAt;
  DateTime? lastEventAt;
  final List<Map<String, dynamic>> recentEvents;

  void record(String event, {Map<String, dynamic>? params, DateTime? at}) {
    final ts = at ?? DateTime.now();
    firstSeenAt ??= ts;
    lastEventAt = ts;
    counts[event] = (counts[event] ?? 0) + 1;
    recentEvents.add({
      'event': event,
      'at': ts.toIso8601String(),
      if (params != null && params.isNotEmpty) 'params': params,
    });
    if (recentEvents.length > maxRecentEvents) {
      recentEvents.removeRange(0, recentEvents.length - maxRecentEvents);
    }
  }

  int countOf(String event) => counts[event] ?? 0;

  Map<String, dynamic> toJson() => {
        'counts': counts,
        if (firstSeenAt != null) 'firstSeenAt': firstSeenAt!.toIso8601String(),
        if (lastEventAt != null) 'lastEventAt': lastEventAt!.toIso8601String(),
        'recent': recentEvents,
      };

  static FunnelTelemetry fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return FunnelTelemetry();
    final rawCounts = json['counts'];
    final parsedCounts = <String, int>{};
    if (rawCounts is Map) {
      for (final e in rawCounts.entries) {
        parsedCounts[e.key.toString()] = (e.value as num?)?.toInt() ?? 0;
      }
    }
    final rawRecent = json['recent'];
    final parsedRecent = <Map<String, dynamic>>[];
    if (rawRecent is List) {
      for (final item in rawRecent.whereType<Map>()) {
        parsedRecent.add(Map<String, dynamic>.from(item));
      }
    }
    return FunnelTelemetry(
      counts: parsedCounts,
      firstSeenAt: DateTime.tryParse(json['firstSeenAt'] as String? ?? ''),
      lastEventAt: DateTime.tryParse(json['lastEventAt'] as String? ?? ''),
      recentEvents: parsedRecent,
    );
  }

  /// Conflict-safe merge taking max event counts across devices.
  static Map<String, dynamic> mergeMaps(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) {
    final a = fromJson(local);
    final b = fromJson(remote);
    final mergedCounts = <String, int>{...a.counts};
    for (final e in b.counts.entries) {
      mergedCounts[e.key] = math.max(mergedCounts[e.key] ?? 0, e.value);
    }
    DateTime? firstSeen;
    if (a.firstSeenAt != null && b.firstSeenAt != null) {
      firstSeen = a.firstSeenAt!.isBefore(b.firstSeenAt!) ? a.firstSeenAt : b.firstSeenAt;
    } else {
      firstSeen = a.firstSeenAt ?? b.firstSeenAt;
    }
    DateTime? lastSeen;
    if (a.lastEventAt != null && b.lastEventAt != null) {
      lastSeen = a.lastEventAt!.isAfter(b.lastEventAt!) ? a.lastEventAt : b.lastEventAt;
    } else {
      lastSeen = a.lastEventAt ?? b.lastEventAt;
    }
    final combinedRecent = [...a.recentEvents, ...b.recentEvents];
    if (combinedRecent.length > maxRecentEvents) {
      combinedRecent.removeRange(0, combinedRecent.length - maxRecentEvents);
    }
    return FunnelTelemetry(
      counts: mergedCounts,
      firstSeenAt: firstSeen,
      lastEventAt: lastSeen,
      recentEvents: combinedRecent,
    ).toJson();
  }
}
