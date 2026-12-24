import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:prepkit/prepkit.dart';

import 'analytics_service.dart';
import 'local_progress_store.dart';
import 'sync_logic.dart';
import 'user_account.dart';

/// Local-First [ProgressStore] backed by Cloud Firestore with:
/// - Monthly/chunked attempt sharding (`attempts_YYYY_MM`, `_p2`, ...)
/// - Conflict-safe cross-device & guest-to-account merging
/// - Multi-account local ownership isolation
/// - Persistent pending sync queue + live sync status notifications
class CloudProgressStore extends ChangeNotifier implements ProgressStore {
  CloudProgressStore({LocalProgressStore? local})
      : _local = local ?? LocalProgressStore();

  final LocalProgressStore _local;

  final Map<String, String> _syncedAttemptShardDigests = {};
  final Set<String> _knownProfileUids = {};

  SyncStateSnapshot _syncState = const SyncStateSnapshot();
  SyncStateSnapshot get syncState => _syncState;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;
  String? get _uid => _firebaseReady ? FirebaseAuth.instance.currentUser?.uid : null;
  bool get _isCurrentUserAnonymous =>
      _firebaseReady && (FirebaseAuth.instance.currentUser?.isAnonymous ?? false);
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> _progressDoc(String uid, String id) =>
      _userDoc(uid).collection('progress').doc(id);

  /// Updates the owner metadata for the currently cached local dataset.
  Future<void> setLocalOwner({required String? uid, required bool isGuest}) =>
      _local.saveOwnerMeta(uid: uid, isGuest: isGuest);

  /// Resets in-memory digests & pending sync queue when switching/clearing local data.
  Future<void> clearLocalSyncState() async {
    _syncedAttemptShardDigests.clear();
    _knownProfileUids.clear();
    await _local.clearAllLocalData();
    _setSyncState(const SyncStateSnapshot());
  }

  void _setSyncState(SyncStateSnapshot next) {
    _syncState = next;
    notifyListeners();
  }

  Future<void> _recordSyncSuccess(String target) async {
    final pending = await _local.loadPendingSyncTargets();
    pending.remove(target);
    await _local.savePendingSyncTargets(pending);
    final now = DateTime.now();
    await _local.saveLastSyncedAt(now);
    _setSyncState(SyncStateSnapshot(
      status: pending.isEmpty ? SyncStatus.synced : SyncStatus.pendingOffline,
      pendingTargets: Set.unmodifiable(pending),
      lastSyncedAt: now,
    ));
  }

  Future<void> _recordSyncFailure(String target, Object error) async {
    final code = error is FirebaseException ? error.code : null;
    final transient = error is! FirebaseException || SyncLogic.isTransientFirebaseCode(code);
    final pending = await _local.loadPendingSyncTargets();
    if (transient) {
      pending.add(target);
      await _local.savePendingSyncTargets(pending);
    }
    _setSyncState(SyncStateSnapshot(
      status: transient ? SyncStatus.pendingOffline : SyncStatus.error,
      pendingTargets: Set.unmodifiable(pending),
      lastSyncedAt: _syncState.lastSyncedAt ?? await _local.loadLastSyncedAt(),
      lastError: error is FirebaseException ? (error.message ?? error.code) : error.toString(),
    ));
  }

  @override
  Future<List<Attempt>> loadAttempts() => _local.loadAttempts();

  @override
  Future<void> saveAttempts(List<Attempt> attempts) async {
    await _local.saveAttempts(attempts);
    await _local.saveSyncTimestamp('attempts', DateTime.now());
    final uid = _uid;
    if (uid == null) return;
    await _pushShardedAttempts(uid, attempts);
  }

  Future<void> _pushShardedAttempts(
    String uid,
    List<Attempt> attempts, {
    bool forceAll = false,
  }) async {
    try {
      final shards = SyncLogic.shardAttempts(attempts);
      final nowIso = DateTime.now().toIso8601String();
      var wrote = false;
      for (final entry in shards.entries) {
        final sig = SyncLogic.shardSignature(entry.value);
        if (!forceAll && _syncedAttemptShardDigests[entry.key] == sig) {
          continue;
        }
        await _progressDoc(uid, entry.key).set({
          'items': entry.value.map((a) => a.toJson()).toList(),
          'updatedAt': nowIso,
        });
        _syncedAttemptShardDigests[entry.key] = sig;
        wrote = true;
      }
      if (wrote || shards.isEmpty) {
        await _recordSyncSuccess('attempts');
      }
    } catch (e) {
      await _recordSyncFailure('attempts', e);
    }
  }

  @override
  Future<List<ExamResult>> loadResults() => _local.loadResults();

  @override
  Future<void> saveResults(List<ExamResult> results) async {
    final bounded = results.length > SyncLogic.maxResultsItems
        ? results.sublist(results.length - SyncLogic.maxResultsItems)
        : results;
    await _local.saveResults(bounded);
    await _local.saveSyncTimestamp('results', DateTime.now());
    final uid = _uid;
    if (uid == null) return;
    await _pushResults(uid, bounded);
  }

  Future<void> _pushResults(String uid, List<ExamResult> results) async {
    try {
      await _progressDoc(uid, 'results').set({
        'items': results.map((r) => r.toJson()).toList(),
        'updatedAt': DateTime.now().toIso8601String(),
      });
      await _recordSyncSuccess('results');
    } catch (e) {
      await _recordSyncFailure('results', e);
    }
  }

  @override
  Future<Map<String, dynamic>?> loadDraft() => _local.loadDraft();

  @override
  Future<void> saveDraft(Map<String, dynamic>? draft) => _local.saveDraft(draft);

  @override
  Future<Map<String, dynamic>?> loadMap(String key) => _local.loadMap(key);

  @override
  Future<void> saveMap(String key, Map<String, dynamic> data) async {
    await _local.saveMap(key, data);
    final now = DateTime.now();
    await _local.saveSyncTimestamp(key, now);
    final uid = _uid;
    if (uid == null) return;
    if (key == 'account') {
      if (data.isEmpty) return;
      await _pushAccountProfile(uid, data, now);
      return;
    }
    if (key == 'srs_cards' || key == 'prefs' || key == 'telemetry') {
      await _pushProgressMap(uid, key, data, now);
    }
  }

  Future<void> _pushAccountProfile(
    String uid,
    Map<String, dynamic> data,
    DateTime now,
  ) async {
    try {
      final docRef = _userDoc(uid);
      final safeName =
          SyncLogic.sanitizeDisplayName('${data['displayName'] ?? ''}') ?? 'ผู้เตรียมสอบ ก.พ.';
      final rawEmail = '${data['email'] ?? ''}';
      final safeEmail = rawEmail.length > SyncLogic.maxEmailLength
          ? rawEmail.substring(0, SyncLogic.maxEmailLength)
          : rawEmail;
      final provider = '${data['provider'] ?? 'guest'}';
      final createdAt = '${data['createdAt'] ?? now.toIso8601String()}';
      final safeCreatedAt = createdAt.length > 40 ? createdAt.substring(0, 40) : createdAt;

      final updateFields = <String, dynamic>{
        'displayName': safeName,
        'email': safeEmail,
        'provider': ['guest', 'email', 'google', 'apple'].contains(provider) ? provider : 'guest',
        'updatedAt': now.toIso8601String(),
      };

      if (_knownProfileUids.contains(uid)) {
        await docRef.update(updateFields);
      } else {
        try {
          await docRef.update(updateFields);
          _knownProfileUids.add(uid);
        } on FirebaseException catch (e) {
          if (e.code == 'not-found') {
            await docRef.set({
              'id': uid,
              'createdAt': safeCreatedAt,
              ...updateFields,
            });
            _knownProfileUids.add(uid);
          } else {
            rethrow;
          }
        }
      }
      await _recordSyncSuccess('account');
    } catch (e) {
      await _recordSyncFailure('account', e);
    }
  }

  Future<void> _pushProgressMap(
    String uid,
    String key,
    Map<String, dynamic> data,
    DateTime now,
  ) async {
    try {
      await _progressDoc(uid, key).set({
        'data': data,
        'updatedAt': now.toIso8601String(),
      });
      await _recordSyncSuccess(key);
    } catch (e) {
      await _recordSyncFailure(key, e);
    }
  }

  /// Pulls remote user profile and progress, safely merges with local state
  /// (when owned by the same user or an upgrading guest), and flushes pending writes.
  Future<void> pullFromCloudIfAvailable() async {
    final uid = _uid;
    final lastSynced = await _local.loadLastSyncedAt();
    final initialPending = await _local.loadPendingSyncTargets();
    if (uid == null) {
      _setSyncState(SyncStateSnapshot(
        status: initialPending.isNotEmpty ? SyncStatus.pendingOffline : SyncStatus.idle,
        pendingTargets: initialPending,
        lastSyncedAt: lastSynced,
      ));
      return;
    }

    _setSyncState(SyncStateSnapshot(
      status: SyncStatus.syncing,
      pendingTargets: initialPending,
      lastSyncedAt: lastSynced,
    ));

    try {
      final (ownerUid, ownerIsGuest) = await _local.loadOwnerMeta();
      final canMergeLocal = SyncLogic.canMergeLocalData(
        localOwnerUid: ownerUid,
        localOwnerIsGuest: ownerIsGuest,
        targetUid: uid,
      );

      if (!canMergeLocal) {
        // Isolate previous non-guest account's local cache before hydrating new user.
        _syncedAttemptShardDigests.clear();
        await _local.clearAllLocalData();
      }

      // 1. Read user profile doc + all progress docs (including monthly shards).
      final userSnap = await _userDoc(uid).get();
      final progressSnap = await _userDoc(uid).collection('progress').get();
      if (userSnap.exists) _knownProfileUids.add(uid);

      // Parse remote profile
      UserAccount? remoteProfile;
      DateTime? remoteProfileUpdatedAt;
      if (userSnap.exists && userSnap.data() != null) {
        final data = userSnap.data()!;
        remoteProfile = UserAccount.fromJson(data);
        remoteProfileUpdatedAt = _parseUpdatedAt(data['updatedAt']);
      }

      // Parse remote progress docs (supports both legacy `attempts` & monthly `attempts_*` shards)
      final remoteAttemptsAll = <Attempt>[];
      var hasLegacyAttemptsDoc = false;
      var remoteResults = <ExamResult>[];
      var remoteCards = <String, CardState>{};
      var remotePrefs = <String, dynamic>{};
      var remoteTelemetry = <String, dynamic>{};
      DateTime? remotePrefsUpdatedAt;

      for (final doc in progressSnap.docs) {
        final raw = doc.data();
        if (SyncLogic.attemptShardIdPattern.hasMatch(doc.id) && raw['items'] is List) {
          final parsed = (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(Attempt.fromJson)
              .toList();
          remoteAttemptsAll.addAll(parsed);
          if (doc.id == 'attempts') {
            hasLegacyAttemptsDoc = true;
          } else {
            _syncedAttemptShardDigests[doc.id] = SyncLogic.shardSignature(parsed);
          }
        } else if (doc.id == 'results' && raw['items'] is List) {
          remoteResults = (raw['items'] as List)
              .whereType<Map<String, dynamic>>()
              .map(ExamResult.fromJson)
              .toList();
        } else if (doc.id == 'srs_cards' && raw['data'] is Map<String, dynamic>) {
          remoteCards = MisconceptionDeck.statesFromJson(
            Map<String, dynamic>.from(raw['data'] as Map<String, dynamic>),
          );
        } else if (doc.id == 'prefs' && raw['data'] is Map<String, dynamic>) {
          remotePrefs = Map<String, dynamic>.from(raw['data'] as Map<String, dynamic>);
          remotePrefsUpdatedAt = _parseUpdatedAt(raw['updatedAt']);
        } else if (doc.id == 'telemetry' && raw['data'] is Map<String, dynamic>) {
          remoteTelemetry = Map<String, dynamic>.from(raw['data'] as Map<String, dynamic>);
        }
      }

      // 2. Load local state (empty if cleared due to account change).
      final localAttempts = canMergeLocal ? await _local.loadAttempts() : <Attempt>[];
      final localResults = canMergeLocal ? await _local.loadResults() : <ExamResult>[];
      final localCards = canMergeLocal
          ? MisconceptionDeck.statesFromJson(await _local.loadMap('srs_cards'))
          : <String, CardState>{};
      final localPrefs =
          canMergeLocal ? (await _local.loadMap('prefs') ?? <String, dynamic>{}) : <String, dynamic>{};
      final localPrefsUpdatedAt =
          canMergeLocal ? await _local.loadSyncTimestamp('prefs') : null;
      final localProfile =
          canMergeLocal ? UserAccount.fromJson(await _local.loadMap('account')) : null;
      final localProfileUpdatedAt =
          canMergeLocal ? await _local.loadSyncTimestamp('account') : null;

      // 3. Merge Attempts & handle sharded migration/push
      final mergedAttempts = mergeAttemptsLists(localAttempts, remoteAttemptsAll);
      if (mergedAttempts.isNotEmpty) {
        await _local.saveAttempts(mergedAttempts);
      }
      final pending = await _local.loadPendingSyncTargets();
      final remoteAttemptIds = {for (final a in remoteAttemptsAll) a.id};
      final hasUnpushedAttempts = mergedAttempts.any((a) => !remoteAttemptIds.contains(a.id));

      if (mergedAttempts.isNotEmpty &&
          (hasUnpushedAttempts || hasLegacyAttemptsDoc || pending.contains('attempts'))) {
        await _pushShardedAttempts(uid, mergedAttempts);
        final afterAttemptPush = await _local.loadPendingSyncTargets();
        if (hasLegacyAttemptsDoc && !afterAttemptPush.contains('attempts')) {
          // Safe cleanup: shards are now written, remove legacy monolithic doc.
          await _progressDoc(uid, 'attempts').delete();
          hasLegacyAttemptsDoc = false;
        }
      }

      // 4. Merge Results
      final mergedResults = SyncLogic.mergeExamResults(localResults, remoteResults);
      if (mergedResults.isNotEmpty) {
        await _local.saveResults(mergedResults);
      }
      if (mergedResults.length > remoteResults.length || pending.contains('results')) {
        await _pushResults(uid, mergedResults);
      }

      // 5. Merge SRS Cards
      final mergedCards = SyncLogic.mergeSrsCards(localCards, remoteCards);
      final mergedCardsJson = {
        for (final e in mergedCards.entries) e.key: e.value.toJson(),
      };
      if (mergedCardsJson.isNotEmpty) {
        await _local.saveMap('srs_cards', mergedCardsJson);
      }
      final cardsChangedForRemote = _cardsDiffer(mergedCards, remoteCards);
      if (mergedCardsJson.isNotEmpty &&
          (cardsChangedForRemote || pending.contains('srs_cards'))) {
        await _pushProgressMap(uid, 'srs_cards', mergedCardsJson, DateTime.now());
      }

      // 6. Merge Prefs
      final mergedPrefs = SyncLogic.mergePrefsMaps(
        local: localPrefs,
        remote: remotePrefs,
        localUpdatedAt: localPrefsUpdatedAt,
        remoteUpdatedAt: remotePrefsUpdatedAt,
      );
      if (mergedPrefs.isNotEmpty) {
        await _local.saveMap('prefs', mergedPrefs);
      }
      if (mergedPrefs.isNotEmpty &&
          (remotePrefs.isEmpty || pending.contains('prefs') ||
              (localPrefsUpdatedAt != null &&
                  (remotePrefsUpdatedAt == null ||
                      localPrefsUpdatedAt.isAfter(remotePrefsUpdatedAt))))) {
        await _pushProgressMap(uid, 'prefs', mergedPrefs, DateTime.now());
      }

      // 7. Merge & sync Profile (`users/{uid}`)
      final authUser = FirebaseAuth.instance.currentUser;
      final authProfile = authUser == null
          ? null
          : UserAccount(
              id: authUser.uid,
              displayName: (authUser.displayName?.trim().isNotEmpty ?? false)
                  ? authUser.displayName!.trim()
                  : (authUser.email?.split('@').first ?? 'ผู้สอบ ก.พ.'),
              email: authUser.email ??
                  (authUser.isAnonymous ? 'บัญชี Guest (Firebase Anonymous)' : ''),
              provider: _isCurrentUserAnonymous
                  ? AuthProviderType.guest
                  : (remoteProfile?.provider ?? localProfile?.provider ?? AuthProviderType.email),
              createdAt: authUser.metadata.creationTime ?? DateTime.now(),
            );
      final mergedProfile = SyncLogic.mergeUserProfiles(
        local: localProfile,
        remote: remoteProfile,
        authAccount: authProfile,
        localUpdatedAt: localProfileUpdatedAt,
        remoteUpdatedAt: remoteProfileUpdatedAt,
      );
      if (mergedProfile != null) {
        await _local.saveMap('account', mergedProfile.toJson());
        if (!userSnap.exists ||
            pending.contains('account') ||
            (localProfileUpdatedAt != null &&
                (remoteProfileUpdatedAt == null ||
                    localProfileUpdatedAt.isAfter(remoteProfileUpdatedAt)))) {
          await _pushAccountProfile(uid, mergedProfile.toJson(), DateTime.now());
        }
      }

      // 8. Merge Telemetry (`telemetry`)
      final localTelemetry =
          canMergeLocal ? (await _local.loadMap('telemetry') ?? <String, dynamic>{}) : <String, dynamic>{};
      if (localTelemetry.isNotEmpty || remoteTelemetry.isNotEmpty) {
        final mergedTelemetry = FunnelTelemetry.mergeMaps(localTelemetry, remoteTelemetry);
        await _local.saveMap('telemetry', mergedTelemetry);
        if (remoteTelemetry.isEmpty || pending.contains('telemetry') || localTelemetry.isNotEmpty) {
          await _pushProgressMap(uid, 'telemetry', mergedTelemetry, DateTime.now());
        }
      }

      // 9. Read-only Server Entitlement (`users/{uid}/billing/entitlement`) & Community Rarity
      try {
        final entSnap = await _userDoc(uid).collection('billing').doc('entitlement').get();
        if (entSnap.exists && entSnap.data() != null) {
          await _local.saveMap('entitlement', entSnap.data()!);
        } else {
          await _local.saveMap('entitlement', {});
        }
      } catch (_) {}

      try {
        final raritySnap = await _db.collection('meta').doc('achievement_rarity').get();
        final data = raritySnap.data();
        final pcts = data?['percentages'];
        final sampleSize = (data?['sampleSize'] as num?)?.toInt() ?? 0;
        if (sampleSize >= 20 && pcts is Map && pcts.isNotEmpty) {
          await _local.saveMap('cohort_rarity', {
            ...Map<String, dynamic>.from(pcts),
            '_sampleSize': '$sampleSize',
          });
        }
      } catch (_) {}

      // Stamp ownership so subsequent sign-ins know who owns this local cache.
      await _local.saveOwnerMeta(uid: uid, isGuest: _isCurrentUserAnonymous);

      final remainingPending = await _local.loadPendingSyncTargets();
      final now = DateTime.now();
      if (remainingPending.isEmpty) {
        await _local.saveLastSyncedAt(now);
      }
      _setSyncState(SyncStateSnapshot(
        status: remainingPending.isEmpty ? SyncStatus.synced : SyncStatus.pendingOffline,
        pendingTargets: Set.unmodifiable(remainingPending),
        lastSyncedAt: remainingPending.isEmpty ? now : await _local.loadLastSyncedAt(),
      ));
    } catch (e) {
      await _recordSyncFailure('pull', e);
    }
  }

  /// Explicitly flushes any queued offline changes or re-syncs with Firestore.
  Future<void> retryPendingSync() => pullFromCloudIfAvailable();

  bool _cardsDiffer(Map<String, CardState> merged, Map<String, CardState> remote) {
    if (merged.length != remote.length) return true;
    for (final entry in merged.entries) {
      final r = remote[entry.key];
      if (r == null) return true;
      if (entry.value.lapses != r.lapses ||
          entry.value.reps != r.reps ||
          entry.value.due != r.due) {
        return true;
      }
    }
    return false;
  }

  DateTime? _parseUpdatedAt(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  Future<void> saveUserProfile(UserAccount account) async {
    await saveMap('account', account.toJson());
  }

  /// Permanently wipes all Firestore documents under `users/{uid}` in safe batches.
  Future<void> deleteCloudUserData(String uid) async {
    if (!_firebaseReady) return;
    final progressSnap = await _userDoc(uid).collection('progress').get();
    final refs = <DocumentReference<Map<String, dynamic>>>[
      for (final doc in progressSnap.docs) doc.reference,
      _userDoc(uid),
    ];
    // Firestore batch supports max 500 writes per commit; chunk by 450 defensively.
    for (var i = 0; i < refs.length; i += 450) {
      final end = (i + 450) < refs.length ? (i + 450) : refs.length;
      final batch = _db.batch();
      for (final ref in refs.sublist(i, end)) {
        batch.delete(ref);
      }
      await batch.commit();
    }
    _knownProfileUids.remove(uid);
    _syncedAttemptShardDigests.clear();
  }
}
