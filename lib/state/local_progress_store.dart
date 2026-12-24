import 'dart:convert';

import 'package:prepkit/prepkit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local-first [ProgressStore] backed by [SharedPreferences].
class LocalProgressStore implements ProgressStore {
  static const _attemptsKey = 'bg.attempts.v1';
  static const _draftKey = 'bg.draft.v1';
  static const _resultsKey = 'bg.results.v1';
  static const _ownerUidKey = 'bg.owner_uid.v1';
  static const _ownerIsGuestKey = 'bg.owner_guest.v1';
  static const _pendingSyncKey = 'bg.pending_sync.v1';
  static const _lastSyncedKey = 'bg.last_synced.v1';
  static const _syncTsPrefix = 'bg.sync_ts.';

  Future<(String? uid, bool isGuest)> loadOwnerMeta() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_ownerUidKey), prefs.getBool(_ownerIsGuestKey) ?? false);
  }

  Future<void> saveOwnerMeta({required String? uid, required bool isGuest}) async {
    final prefs = await SharedPreferences.getInstance();
    if (uid == null || uid.isEmpty) {
      await prefs.remove(_ownerUidKey);
    } else {
      await prefs.setString(_ownerUidKey, uid);
    }
    await prefs.setBool(_ownerIsGuestKey, isGuest);
  }

  Future<Set<String>> loadPendingSyncTargets() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_pendingSyncKey) ?? const []).toSet();
  }

  Future<void> savePendingSyncTargets(Set<String> targets) async {
    final prefs = await SharedPreferences.getInstance();
    if (targets.isEmpty) {
      await prefs.remove(_pendingSyncKey);
    } else {
      await prefs.setStringList(_pendingSyncKey, targets.toList()..sort());
    }
  }

  Future<DateTime?> loadLastSyncedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastSyncedKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> saveLastSyncedAt(DateTime? at) async {
    final prefs = await SharedPreferences.getInstance();
    if (at == null) {
      await prefs.remove(_lastSyncedKey);
    } else {
      await prefs.setString(_lastSyncedKey, at.toIso8601String());
    }
  }

  Future<DateTime?> loadSyncTimestamp(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_syncTsPrefix$key');
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> saveSyncTimestamp(String key, DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_syncTsPrefix$key', at.toIso8601String());
  }

  Future<void> clearAllLocalData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_attemptsKey);
    await prefs.remove(_resultsKey);
    await prefs.remove(_draftKey);
    await prefs.remove('bg.map.srs_cards');
    await prefs.remove('bg.map.account');
    await prefs.remove('bg.map.telemetry');
    await prefs.remove('bg.map.entitlement');
    await prefs.remove(_ownerUidKey);
    await prefs.remove(_ownerIsGuestKey);
    await prefs.remove(_pendingSyncKey);
    await prefs.remove(_lastSyncedKey);
    for (final k in ['attempts', 'results', 'srs_cards', 'prefs', 'account', 'telemetry']) {
      await prefs.remove('$_syncTsPrefix$k');
    }
  }

  @override
  Future<List<Attempt>> loadAttempts() async {
    final prefs = await SharedPreferences.getInstance();
    return decodeAttempts(prefs.getString(_attemptsKey));
  }

  @override
  Future<void> saveAttempts(List<Attempt> attempts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_attemptsKey, encodeAttempts(attempts));
  }

  @override
  Future<Map<String, dynamic>?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveDraft(Map<String, dynamic>? draft) async {
    final prefs = await SharedPreferences.getInstance();
    if (draft == null) {
      await prefs.remove(_draftKey);
    } else {
      await prefs.setString(_draftKey, jsonEncode(draft));
    }
  }

  @override
  Future<List<ExamResult>> loadResults() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_resultsKey);
    if (raw == null) return [];
    try {
      return [for (final j in jsonDecode(raw) as List) ExamResult.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> saveResults(List<ExamResult> results) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_resultsKey, jsonEncode([for (final r in results) r.toJson()]));
  }

  @override
  Future<Map<String, dynamic>?> loadMap(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('bg.map.$name');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveMap(String name, Map<String, dynamic> value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bg.map.$name', jsonEncode(value));
  }
}
