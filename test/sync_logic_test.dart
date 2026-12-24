import 'dart:convert';
import 'dart:io';

import 'package:baigorpor/state/app_state.dart';
import 'package:baigorpor/state/sync_logic.dart';
import 'package:baigorpor/state/user_account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

Map<String, dynamic> _readContent(String name) =>
    jsonDecode(File('assets/content/$name').readAsStringSync()) as Map<String, dynamic>;

Attempt _mkAttempt(String id, DateTime at, {bool correct = true}) => Attempt(
      id: id,
      itemId: 'q_$id',
      letter: 'ก',
      correct: correct,
      at: at,
      mode: 'drill',
    );

ExamResult _mkResult(String id, DateTime at, int correct, int total) => ExamResult(
      id: id,
      title: 'จำลอง e-Exam',
      correct: correct,
      total: total,
      answered: total,
      byCategory: {'A1': (correct, total)},
      finishedAt: at,
      elapsed: const Duration(minutes: 25),
    );

void main() {
  group('SyncLogic.sanitizeDisplayName', () {
    test('returns null on empty/whitespace and trims cleanly', () {
      expect(SyncLogic.sanitizeDisplayName('   '), isNull);
      expect(SyncLogic.sanitizeDisplayName('  ผู้สอบ ก.พ.  '), 'ผู้สอบ ก.พ.');
    });

    test('clamps names exceeding 80 characters without breaking Thai graphemes', () {
      final longThai = List.filled(50, 'กิ').join(); // 50 graphemes, 100 UTF-16 code units
      final sanitized = SyncLogic.sanitizeDisplayName(longThai)!;
      expect(sanitized.length, lessThanOrEqualTo(SyncLogic.maxDisplayNameLength));
      expect(sanitized.characters.length, lessThanOrEqualTo(SyncLogic.maxDisplayNameLength));
      expect(sanitized.endsWith('กิ'), isTrue);
    });
  });

  group('SyncLogic.shardAttempts', () {
    test('partitions attempts by UTC month, deduplicates, and matches rules regex', () {
      final a1 = _mkAttempt('1', DateTime.utc(2026, 10, 15, 9));
      final a2 = _mkAttempt('2', DateTime.utc(2026, 11, 28, 13));
      final a2Dup = _mkAttempt('2', DateTime.utc(2026, 11, 28, 13));
      final a3 = _mkAttempt('3', DateTime.utc(2026, 11, 29, 8));

      final shards = SyncLogic.shardAttempts([a2, a1, a2Dup, a3]);
      expect(shards.keys, containsAll(['attempts_2026_10', 'attempts_2026_11']));
      expect(shards['attempts_2026_10']!.map((a) => a.id), ['1']);
      expect(shards['attempts_2026_11']!.map((a) => a.id), ['2', '3']);
      for (final key in shards.keys) {
        expect(SyncLogic.attemptShardIdPattern.hasMatch(key), isTrue);
      }
    });

    test('splits oversized month buckets into _p2, _p3 overflow shards', () {
      final list = [
        for (var i = 0; i < 5; i++)
          _mkAttempt('m$i', DateTime.utc(2026, 11, 1, 10, i)),
      ];
      final shards = SyncLogic.shardAttempts(list, maxPerShard: 2);
      expect(
        shards.keys.toList(),
        ['attempts_2026_11', 'attempts_2026_11_p2', 'attempts_2026_11_p3'],
      );
      expect(shards['attempts_2026_11']!.length, 2);
      expect(shards['attempts_2026_11_p2']!.length, 2);
      expect(shards['attempts_2026_11_p3']!.length, 1);
      for (final key in shards.keys) {
        expect(SyncLogic.attemptShardIdPattern.hasMatch(key), isTrue);
      }
    });
  });

  group('SyncLogic conflict-safe merging', () {
    test('mergeExamResults deduplicates and sorts chronologically', () {
      final t1 = DateTime.utc(2026, 11, 1, 8);
      final t2 = DateTime.utc(2026, 11, 2, 9);
      final merged = SyncLogic.mergeExamResults(
        [_mkResult('e2', t2, 20, 30)],
        [_mkResult('e1', t1, 18, 30), _mkResult('e2', t2, 20, 30)],
      );
      expect(merged.map((r) => r.id), ['e1', 'e2']);
    });

    test('mergeSrsCards prefers higher lapses, then reps, then later due', () {
      final d1 = DateTime.utc(2026, 11, 20);
      final d2 = DateTime.utc(2026, 11, 25);
      final local = {
        'c1': CardState(due: d1, reps: 0, lapses: 1), // lapsed more recently
        'c2': CardState(due: d2, reps: 3, lapses: 0), // more reps
      };
      final remote = {
        'c1': CardState(due: d2, reps: 2, lapses: 0),
        'c2': CardState(due: d1, reps: 1, lapses: 0),
        'c3': CardState(due: d1, reps: 1, lapses: 0),
      };
      final merged = SyncLogic.mergeSrsCards(local, remote);
      expect(merged.keys, containsAll(['c1', 'c2', 'c3']));
      expect(merged['c1']!.lapses, 1);
      expect(merged['c2']!.reps, 3);
      expect(merged['c3']!.reps, 1);
    });

    test('mergePrefsMaps picks newer settings while taking max counters', () {
      final older = {
        'track': 'bachelor',
        'role': 'นักวิชาการคอมพิวเตอร์',
        'dark': false,
        'srsReviews': 12,
        'lawConsults': 3,
        'errorTags': {'concept': 4, 'careless': 1},
        'entered': true,
      };
      final newer = {
        'track': 'master',
        'dark': true,
        'srsReviews': 7,
        'lawConsults': 9,
        'errorTags': {'concept': 2, 'time': 5},
        'entered': false,
      };
      final merged = SyncLogic.mergePrefsMaps(
        local: older,
        remote: newer,
        localUpdatedAt: DateTime.utc(2026, 11, 1),
        remoteUpdatedAt: DateTime.utc(2026, 11, 2),
      );
      expect(merged['track'], 'master');
      expect(merged['dark'], isTrue);
      expect(merged['role'], 'นักวิชาการคอมพิวเตอร์'); // retained from older
      expect(merged['srsReviews'], 12); // max preserved
      expect(merged['lawConsults'], 9); // max preserved
      expect(merged['errorTags'], {'concept': 4, 'careless': 1, 'time': 5});
      expect(merged['entered'], isTrue);
    });

    test('mergeUserProfiles honors latest updated displayName and earliest createdAt', () {
      final earlier = DateTime.utc(2026, 10, 1);
      final later = DateTime.utc(2026, 11, 1);
      final local = UserAccount(
        id: 'u1',
        displayName: 'ชื่อใหม่บนเครื่อง',
        email: 'a@test.com',
        provider: AuthProviderType.email,
        createdAt: later,
      );
      final remote = UserAccount(
        id: 'u1',
        displayName: 'ชื่อเก่าบน Cloud',
        email: 'a@test.com',
        provider: AuthProviderType.email,
        createdAt: earlier,
      );
      final merged = SyncLogic.mergeUserProfiles(
        local: local,
        remote: remote,
        localUpdatedAt: DateTime.utc(2026, 11, 28, 12),
        remoteUpdatedAt: DateTime.utc(2026, 11, 28, 10),
      )!;
      expect(merged.displayName, 'ชื่อใหม่บนเครื่อง');
      expect(merged.createdAt, earlier);
    });
  });

  group('SyncLogic security isolation & error classification', () {
    test('prevents merging local non-guest cache into a different signed-in uid', () {
      expect(
        SyncLogic.canMergeLocalData(
          localOwnerUid: null,
          localOwnerIsGuest: false,
          targetUid: 'userB',
        ),
        isTrue,
      );
      expect(
        SyncLogic.canMergeLocalData(
          localOwnerUid: 'anon_123',
          localOwnerIsGuest: true,
          targetUid: 'userB',
        ),
        isTrue,
      );
      expect(
        SyncLogic.canMergeLocalData(
          localOwnerUid: 'userA',
          localOwnerIsGuest: false,
          targetUid: 'userA',
        ),
        isTrue,
      );
      expect(
        SyncLogic.canMergeLocalData(
          localOwnerUid: 'userA',
          localOwnerIsGuest: false,
          targetUid: 'userB',
        ),
        isFalse,
      );
    });

    test('classifies transient network errors vs permanent policy errors', () {
      expect(SyncLogic.isTransientFirebaseCode('unavailable'), isTrue);
      expect(SyncLogic.isTransientFirebaseCode('deadline-exceeded'), isTrue);
      expect(SyncLogic.isTransientFirebaseCode('permission-denied'), isFalse);
      expect(SyncLogic.isTransientFirebaseCode('invalid-argument'), isFalse);
      expect(SyncLogic.isTransientFirebaseCode('unauthenticated'), isFalse);
    });
  });

  group('AppState validation & account isolation', () {
    late ContentBundle bundle;

    setUpAll(() {
      bundle = ContentBundle.fromJson(
        bank: _readContent('bank.json'),
        blocks: _readContent('blocks.json'),
        exhibits: _readContent('exhibits.json'),
        taxonomy: _readContent('taxonomy.json'),
        references: _readContent('references.json'),
        alerts: _readContent('alerts.json'),
      );
    });

    test('updateDisplayName enforces 1..80 char limit and signOut wipes learning session data', () async {
      final state = AppState(
        content: bundle,
        store: MemoryProgressStore(),
        attempts: [_mkAttempt('a1', DateTime.utc(2026, 11, 28))],
        cards: const {},
        results: const [],
      );

      expect(await state.updateDisplayName('   '), isFalse);
      final tooLong = List.filled(100, 'A').join();
      expect(await state.updateDisplayName(tooLong), isTrue);
      expect(state.currentUser.displayName.length, 80);

      state.setDreamRole('นักวิเคราะห์นโยบายและแผน');
      state.setThemeMode(ThemeMode.dark);
      await state.recordErrorReflection('concept');
      expect(state.attempts.length, 1);

      await state.signOut();
      expect(state.attempts, isEmpty);
      expect(state.results, isEmpty);
      expect(state.errorTagCounts, isEmpty);
      expect(state.isSignedIn, isFalse);
      expect(state.hasEnteredApp, isFalse);
    });
  });
}
