import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import 'user_account.dart';

/// Lifecycle states for Cloud Firestore synchronization.
enum SyncStatus {
  idle,
  syncing,
  synced,
  pendingOffline,
  error,
}

/// Immutable snapshot of Cloud synchronization state for UI display.
class SyncStateSnapshot {
  const SyncStateSnapshot({
    this.status = SyncStatus.idle,
    this.pendingTargets = const {},
    this.lastSyncedAt,
    this.lastError,
  });

  final SyncStatus status;
  final Set<String> pendingTargets;
  final DateTime? lastSyncedAt;
  final String? lastError;

  bool get hasPending => pendingTargets.isNotEmpty;
  int get pendingCount => pendingTargets.length;
}

/// Pure, testable synchronization, sharding, validation, and merge helpers.
abstract final class SyncLogic {
  static const int maxDisplayNameLength = 80;
  static const int maxEmailLength = 160;
  static const int maxShardItems = 1500;
  static const int maxResultsItems = 3000;

  static final RegExp attemptShardIdPattern = RegExp(
    r'^attempts(_[0-9]{4}_(0[1-9]|1[0-2])(_p[1-9][0-9]?)?)?$',
  );

  /// Trims and safely clamps a display name to Firestore Rules' 1..80 char limit
  /// without breaking Unicode grapheme clusters (including Thai combining marks).
  static String? sanitizeDisplayName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final buf = StringBuffer();
    var graphemeCount = 0;
    for (final cluster in trimmed.characters) {
      if (graphemeCount >= maxDisplayNameLength ||
          buf.length + cluster.length > maxDisplayNameLength) {
        break;
      }
      buf.write(cluster);
      graphemeCount++;
    }
    final clean = buf.toString().trim();
    return clean.isEmpty ? null : clean;
  }

  /// Monthly UTC shard doc prefix for an attempt timestamp (e.g. `attempts_2026_11`).
  static String monthShardPrefix(DateTime at) {
    final utc = at.toUtc();
    final month = utc.month.toString().padLeft(2, '0');
    return 'attempts_${utc.year}_$month';
  }

  /// Partitions deduplicated, chronologically sorted attempts into bounded
  /// monthly Firestore documents (`attempts_YYYY_MM`, overflowing to `_p2`, `_p3`).
  static Map<String, List<Attempt>> shardAttempts(
    Iterable<Attempt> attempts, {
    int maxPerShard = maxShardItems,
  }) {
    final sorted = mergeAttemptsLists(attempts, const []);
    if (sorted.isEmpty) return const {};

    final byMonth = <String, List<Attempt>>{};
    for (final attempt in sorted) {
      final prefix = monthShardPrefix(attempt.at);
      byMonth.putIfAbsent(prefix, () => []).add(attempt);
    }

    final shards = <String, List<Attempt>>{};
    final effectiveCap = maxPerShard.clamp(1, 5000);
    for (final entry in byMonth.entries) {
      final list = entry.value;
      if (list.length <= effectiveCap) {
        shards[entry.key] = list;
        continue;
      }
      var part = 1;
      for (var i = 0; i < list.length; i += effectiveCap) {
        final end = math.min(i + effectiveCap, list.length);
        final key = part == 1 ? entry.key : '${entry.key}_p$part';
        shards[key] = list.sublist(i, end);
        part++;
      }
    }
    return shards;
  }

  /// Deterministic in-session signature for dirty-shard change detection.
  static String shardSignature(List<Attempt> items) =>
      '${items.length}:${Object.hashAll(items.map((a) => a.id))}';

  /// Merges and deduplicates mock exam results chronologically.
  static List<ExamResult> mergeExamResults(
    Iterable<ExamResult> local,
    Iterable<ExamResult> remote,
  ) {
    final byKey = <String, ExamResult>{};
    for (final r in [...local, ...remote]) {
      final key =
          '${r.id}|${r.finishedAt.toUtc().microsecondsSinceEpoch}|${r.total}|${r.correct}';
      byKey.putIfAbsent(key, () => r);
    }
    return byKey.values.toList()
      ..sort((a, b) => a.finishedAt.compareTo(b.finishedAt));
  }

  /// Merges SM-2 card states safely across devices using monotonic progress order.
  static Map<String, CardState> mergeSrsCards(
    Map<String, CardState> local,
    Map<String, CardState> remote,
  ) {
    final merged = <String, CardState>{};
    final keys = {...local.keys, ...remote.keys};
    for (final id in keys) {
      final a = local[id];
      final b = remote[id];
      if (a == null) {
        merged[id] = b!;
      } else if (b == null) {
        merged[id] = a;
      } else {
        merged[id] = _pickNewerCardState(a, b);
      }
    }
    return merged;
  }

  static CardState _pickNewerCardState(CardState a, CardState b) {
    if (a.lapses != b.lapses) return a.lapses > b.lapses ? a : b;
    if (a.reps != b.reps) return a.reps > b.reps ? a : b;
    return a.due.isAfter(b.due) ? a : b;
  }

  /// Merges preference maps: latest device wins for settings, max wins for counters.
  static Map<String, dynamic> mergePrefsMaps({
    required Map<String, dynamic> local,
    required Map<String, dynamic> remote,
    DateTime? localUpdatedAt,
    DateTime? remoteUpdatedAt,
  }) {
    if (local.isEmpty) return Map<String, dynamic>.from(remote);
    if (remote.isEmpty) return Map<String, dynamic>.from(local);

    final bool remoteIsNewer;
    if (remoteUpdatedAt != null && localUpdatedAt != null) {
      remoteIsNewer = remoteUpdatedAt.isAfter(localUpdatedAt);
    } else if (remoteUpdatedAt != null) {
      remoteIsNewer = true;
    } else {
      remoteIsNewer = false;
    }

    final older = remoteIsNewer ? local : remote;
    final newer = remoteIsNewer ? remote : local;
    final merged = <String, dynamic>{...older, ...newer};

    final localSrs = (local['srsReviews'] as num?)?.toInt() ?? 0;
    final remoteSrs = (remote['srsReviews'] as num?)?.toInt() ?? 0;
    merged['srsReviews'] = math.max(localSrs, remoteSrs);

    final localLaw = (local['lawConsults'] as num?)?.toInt() ?? 0;
    final remoteLaw = (remote['lawConsults'] as num?)?.toInt() ?? 0;
    merged['lawConsults'] = math.max(localLaw, remoteLaw);

    final mergedTags = <String, int>{};
    for (final map in [local['errorTags'], remote['errorTags']]) {
      if (map is Map) {
        for (final entry in map.entries) {
          final key = entry.key.toString();
          final val = (entry.value as num?)?.toInt() ?? 0;
          mergedTags[key] = math.max(mergedTags[key] ?? 0, val);
        }
      }
    }
    merged['errorTags'] = mergedTags;

    merged['entered'] =
        (local['entered'] as bool? ?? false) || (remote['entered'] as bool? ?? false);

    return merged;
  }

  /// Merges local cached profile, remote Firestore profile, and live FirebaseAuth account.
  static UserAccount? mergeUserProfiles({
    UserAccount? local,
    UserAccount? remote,
    UserAccount? authAccount,
    DateTime? localUpdatedAt,
    DateTime? remoteUpdatedAt,
  }) {
    final anchor = authAccount ?? remote ?? local;
    if (anchor == null) return null;

    final localName = local == null ? null : sanitizeDisplayName(local.displayName);
    final remoteName = remote == null ? null : sanitizeDisplayName(remote.displayName);
    final authName = authAccount == null ? null : sanitizeDisplayName(authAccount.displayName);

    String resolvedName = anchor.displayName;
    if (remoteName != null &&
        localName != null &&
        localUpdatedAt != null &&
        (remoteUpdatedAt == null || localUpdatedAt.isAfter(remoteUpdatedAt))) {
      resolvedName = localName;
    } else if (remoteName != null) {
      resolvedName = remoteName;
    } else if (authName != null) {
      resolvedName = authName;
    } else if (localName != null) {
      resolvedName = localName;
    }

    final safeName = sanitizeDisplayName(resolvedName) ?? 'ผู้เตรียมสอบ ก.พ.';
    final earliestCreated = [
      if (local != null) local.createdAt,
      if (remote != null) remote.createdAt,
      if (authAccount != null) authAccount.createdAt,
    ].reduce((a, b) => a.isBefore(b) ? a : b);

    return UserAccount(
      id: anchor.id,
      displayName: safeName,
      email: anchor.email.isNotEmpty ? anchor.email : (remote?.email ?? local?.email ?? ''),
      provider: anchor.provider,
      createdAt: earliestCreated,
    );
  }

  /// Determines whether existing local progress belongs to a guest session or the
  /// same authenticated user (safe to merge), rather than another signed-in account.
  static bool canMergeLocalData({
    required String? localOwnerUid,
    required bool localOwnerIsGuest,
    required String targetUid,
  }) {
    if (localOwnerUid == null || localOwnerUid.isEmpty || localOwnerUid == 'guest_local') {
      return true;
    }
    if (localOwnerIsGuest) return true;
    return localOwnerUid == targetUid;
  }

  /// Returns true when a Firestore/network error is transient and worth retrying later.
  static bool isTransientFirebaseCode(String? code) => switch (code) {
        'unavailable' ||
        'deadline-exceeded' ||
        'aborted' ||
        'cancelled' ||
        'resource-exhausted' ||
        'internal' ||
        'unknown' =>
          true,
        _ => false,
      };
}
