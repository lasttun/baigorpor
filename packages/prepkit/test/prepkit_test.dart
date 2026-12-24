import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prepkit/prepkit.dart';

Map<String, dynamic> _readJson(String rel) =>
    jsonDecode(File('../../assets/content/$rel').readAsStringSync()) as Map<String, dynamic>;

void main() {
  late ContentBundle bundle;

  setUpAll(() {
    bundle = ContentBundle.fromJson(
      bank: _readJson('bank.json'),
      blocks: _readJson('blocks.json'),
      exhibits: _readJson('exhibits.json'),
      taxonomy: _readJson('taxonomy.json'),
      references: _readJson('references.json'),
      alerts: _readJson('alerts.json'),
    );
  });

  test('shipped OCSC sample bank passes ContentBundle.validate()', () {
    expect(bundle.validate(), isEmpty);
    expect(bundle.active.length, 2255);
  });

  test('mixedPaper matches OCSC 50/25/25 exam weight and exact 16-cluster blueprint quotas', () {
    final paper = mixedPaper(bundle, n: 100, seed: 42);
    expect(paper.length, 100);
    expect(paper.map((i) => i.id).toSet().length, 100);
    expect(paper.where((i) => i.category == 'A1').length, 50);
    expect(paper.where((i) => i.category == 'A2').length, 25);
    expect(paper.where((i) => i.category == 'A3').length, 25);

    final byCluster = <String, int>{};
    for (final item in paper) {
      byCluster[item.cluster ?? ''] = (byCluster[item.cluster ?? ''] ?? 0) + 1;
    }
    // Exact taxonomy.json blueprint for a 100-question OCSC paper.
    expect(byCluster['A1.SEQ'], 5);
    expect(byCluster['A1.MATH'], 5);
    expect(byCluster['A1.DATA'], 5);
    expect(byCluster['A1.SYM'], 10);
    expect(byCluster['A1.LANG'], 5);
    expect(byCluster['A1.LOGIC'], 10);
    expect(byCluster['A1.THAI'], 10);
    expect(byCluster['A2.CONV'], 5);
    expect(byCluster['A2.VOCAB'], 5);
    expect(byCluster['A2.GRAM'], 7);
    expect(byCluster['A2.READ'], 8);
    expect(byCluster['A3.ADMIN'], 6);
    expect(byCluster['A3.GOOD'], 5);
    expect(byCluster['A3.PROC'], 5);
    expect(byCluster['A3.TORT'], 4);
    expect(byCluster['A3.ETHICS'], 5);
  });

  test('mixedPaper prioritizes unseen items within each cluster', () {
    final firstPaper = mixedPaper(bundle, n: 100, seed: 7);
    final seenIds = firstPaper.map((i) => i.id).toSet();
    final secondPaper = mixedPaper(bundle, n: 100, seed: 8, seen: seenIds);
    expect(secondPaper.length, 100);
    // Clusters with >= 2x quota should draw zero repeats from the first paper.
    for (final cl in ['A1.MATH', 'A1.DATA', 'A1.LOGIC', 'A1.THAI', 'A2.CONV', 'A2.VOCAB', 'A2.GRAM', 'A2.READ', 'A3.ADMIN', 'A3.GOOD', 'A3.PROC', 'A3.TORT', 'A3.ETHICS']) {
      final overlap = secondPaper.where((i) => i.cluster == cl && seenIds.contains(i.id)).length;
      expect(overlap, 0, reason: 'Expected no repeat in $cl on 2nd mock');
    }
  });

  test('bachelor (60/50/60) vs master (65/50/60) multi-gate pass marks work accurately', () {
    final p = Progress(bundle, const []);
    expect(p.passMarkFor('A1', track: 'bachelor'), 0.60);
    expect(p.passMarkFor('A1', track: 'master'), 0.65);
    expect(p.passMarkFor('A2', track: 'master'), 0.50);
    expect(p.passMarkFor('A3', track: 'master'), 0.60);

    // 100% score on A2 (50% gate) and A3 (60% gate), ~62% on A1:
    // Passes bachelor (needs 60%), fails/close on master (needs 65%).
    const s = Score(
      correct: 20,
      total: 30,
      byCategory: {'A1': (62, 100), 'A2': (15, 25), 'A3': (20, 25)},
    );
    expect(s.passesGates(p.passMarks(track: 'bachelor')), isTrue);
    expect(s.passesGates(p.passMarks(track: 'master')), isFalse);
  });

  test('alerts map to Thai statutory citations', () {
    final alert = bundle.alerts.first;
    final hits = bundle.itemsCiting(alert.sections);
    expect(hits.map((i) => i.id), contains('GP-A3-001'));
  });

  test('MisconceptionDeck SM-2 schedules reviews and prioritizes due cards', () {
    final deck = MisconceptionDeck(bundle, {});
    final now = DateTime(2026, 11, 20, 9, 0);
    final cards = deck.session(now);
    expect(cards, isNotEmpty);

    deck.answer(cards.first.id, Recall.good, now);
    expect(deck.dueCount(now.add(const Duration(hours: 23))), 0);
    expect(deck.dueCount(now.add(const Duration(hours: 25))), 1);
  });

  test('tokens.json parses both light and dark themes cleanly', () {
    final raw = File('../../assets/brand/tokens.json').readAsStringSync();
    final light = PrepTokens.parse(raw, themeId: 'light');
    final dark = PrepTokens.parse(raw, themeId: 'dark');
    expect(light.fontSans, 'LINESeedSansTH');
    expect(light.action, isNot(dark.action));
    expect(prepTheme(light).scaffoldBackgroundColor, light.ground);
  });
}
