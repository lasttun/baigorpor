import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';

/// Sleek interactive Thai-only Flashcard pop-up dialog for spaced recall review.
///
/// When launched from a finished drill/exam report, pass [preferredCardIds]
/// (and optionally [preferredCategory] / [contextLabel]) so learners review
/// the exact subject and traps they just missed instead of unrelated cards.
Future<void> showFlashcardPopup(
  BuildContext context,
  AppState state, {
  Set<String>? preferredCardIds,
  String? preferredCategory,
  String? contextLabel,
}) {
  final allMis = state.content.taxonomy.misconceptions;

  List<Misconception> resolveCards() {
    if (preferredCardIds != null && preferredCardIds.isNotEmpty) {
      final matched = <Misconception>[];
      final seen = <String>{};
      for (final id in preferredCardIds) {
        final card = allMis[id];
        if (card != null && seen.add(card.id)) matched.add(card);
      }
      // If a drill only triggered 1-2 unique misconception IDs, pad with related
      // cards from the same category so learners can continue reviewing smoothly.
      if (matched.length < 5 && preferredCategory != null && preferredCategory.isNotEmpty) {
        for (final item in state.content.items) {
          if (item.category != preferredCategory) continue;
          for (final id in item.misconceptions.values) {
            final card = allMis[id];
            if (card != null && seen.add(card.id)) {
              matched.add(card);
              if (matched.length >= 10) return matched;
            }
          }
        }
      }
      if (matched.isNotEmpty) return matched;
    }
    if (preferredCategory != null && preferredCategory.isNotEmpty) {
      final categoryMisIds = <String>{
        for (final item in state.content.items)
          if (item.category == preferredCategory) ...item.misconceptions.values,
      };
      final matched = [
        for (final id in categoryMisIds)
          if (allMis[id] case final Misconception card) card,
      ];
      if (matched.isNotEmpty) return matched.take(10).toList(growable: false);
    }
    return state.deck.session(DateTime.now(), newLimit: 10);
  }

  final cards = resolveCards();
  final resolvedContextLabel = contextLabel ??
      (preferredCategory != null && preferredCategory.isNotEmpty
          ? state.content.taxonomy.categories[preferredCategory]
          : null);

  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _FlashcardDialog(
      state: state,
      cards: cards,
      contextLabel: resolvedContextLabel,
    ),
  );
}

class _FlashcardDialog extends StatefulWidget {
  const _FlashcardDialog({
    required this.state,
    required this.cards,
    required this.contextLabel,
  });

  final AppState state;
  final List<Misconception> cards;
  final String? contextLabel;

  @override
  State<_FlashcardDialog> createState() => _FlashcardDialogState();
}

class _FlashcardDialogState extends State<_FlashcardDialog> {
  late List<Misconception> _cards;
  int _index = 0;
  bool _flipped = false;
  late bool _completed;
  bool _busyTap = false;

  @override
  void initState() {
    super.initState();
    _cards = List<Misconception>.of(widget.cards);
    _completed = _cards.isEmpty;
  }

  void _toggleFlip() {
    if (_completed || _cards.isEmpty) return;
    setState(() => _flipped = !_flipped);
  }

  void _goTo(int nextIndex) {
    if (_cards.isEmpty) return;
    if (nextIndex < 0) return;
    setState(() {
      _flipped = false;
      if (nextIndex >= _cards.length) {
        _completed = true;
      } else {
        _completed = false;
        _index = nextIndex;
      }
    });
  }

  void _rate(Recall recall) {
    if (_busyTap || _completed || _cards.isEmpty) return;
    _busyTap = true;
    final cardId = _cards[_index].id;
    setState(() {
      _flipped = false;
      if (_index + 1 < _cards.length) {
        _index++;
      } else {
        _completed = true;
      }
    });
    // Allow rapid sequential ratings immediately after UI updates.
    _busyTap = false;
    unawaited(widget.state.rateSrsCard(cardId, recall).catchError((Object _) {}));
  }

  void _loadNextBatch() {
    final seen = _cards.map((c) => c.id).toSet();
    final session = widget.state.deck.session(DateTime.now(), newLimit: 10);
    final fresh = session.where((c) => !seen.contains(c.id)).toList(growable: false);
    final nextDeck = fresh.isNotEmpty ? fresh : session;
    if (nextDeck.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _cards = nextDeck;
      _index = 0;
      _flipped = false;
      _completed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final cards = _cards;
    final current = !_completed && cards.isNotEmpty ? cards[_index] : null;
    final progress = cards.isEmpty ? 1.0 : ((_completed ? cards.length : _index + 1) / cards.length);
    final resolvedContextLabel = widget.contextLabel;

    return Dialog(
      backgroundColor: k.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: k.actionTint,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _completed ? 'ทบทวนเสร็จแล้ว' : 'แฟลชการ์ด ${_index + 1} / ${cards.length}',
                      style: t.labelMedium?.copyWith(color: k.action, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Spacer(),
                  if (!_completed && cards.length > 1) ...[
                    IconButton(
                      tooltip: 'ใบก่อนหน้า',
                      visualDensity: VisualDensity.compact,
                      onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton(
                      tooltip: 'ใบถัดไป',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _goTo(_index + 1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                  IconButton(
                    tooltip: 'ปิด',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (resolvedContextLabel != null && resolvedContextLabel.isNotEmpty) ...[
                Text(
                  resolvedContextLabel,
                  style: t.labelSmall?.copyWith(color: k.inkMuted),
                ),
                const SizedBox(height: 6),
              ],
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: k.sunken,
                  color: _completed ? k.pass : k.action,
                ),
              ),
              const SizedBox(height: 16),
              if (_completed || current == null) ...[
                PrepCard(
                  elevated: false,
                  color: k.ground,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
                  child: Column(
                    children: [
                      Icon(Icons.celebration_rounded, size: 42, color: k.pass),
                      const SizedBox(height: 10),
                      Text('ทบทวนแฟลชการ์ดครบชุดแล้ว!', style: t.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'ระบบคำนวณช่วงเวลาทบทวนรอบถัดไปให้อัตโนมัติแล้ว',
                        style: t.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _loadNextBatch,
                        child: const Text('ทบทวนชุดถัดไป'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('เสร็จสิ้น'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Material(
                  color: _flipped ? k.ground : k.surface,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _toggleFlip,
                    child: KeyedSubtree(
                      key: ValueKey('${current.id}_$_flipped'),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _flipped ? k.pass.withValues(alpha: 0.45) : k.line,
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(current.title, style: t.labelMedium?.copyWith(color: k.inkMuted)),
                            const SizedBox(height: 8),
                            if (!_flipped) ...[
                              Text(
                                'ความเข้าใจผิดที่พบบ่อย:',
                                style: t.labelMedium?.copyWith(color: k.miss),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '"${current.belief}"',
                                style: t.titleMedium?.copyWith(height: 1.5),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'ลองนึกหลักที่ถูกต้องในใจก่อน แล้วแตะการ์ดหรือกดดูเฉลย',
                                style: t.bodySmall,
                              ),
                            ] else ...[
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: StatusPill('หลักที่ถูกต้อง', tone: Tone.pass),
                              ),
                              const SizedBox(height: 8),
                              Text(current.correctRule, style: t.titleSmall?.copyWith(height: 1.5)),
                              if (current.fix.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: k.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: k.line),
                                  ),
                                  child: Text('ทริคจำแม่น: ${current.fix}', style: t.bodySmall?.copyWith(height: 1.45)),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                'แตะที่การ์ดเพื่อกลับไปดูด้านคำถาม',
                                style: t.labelSmall?.copyWith(color: k.inkMuted),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (!_flipped)
                  FilledButton.icon(
                    onPressed: _toggleFlip,
                    icon: const Icon(Icons.flip_rounded, size: 18),
                    label: const Text('พลิกดูหลักจำที่ถูก'),
                  )
                else ...[
                  Text(
                    'ประเมินความจำของคุณเพื่อตั้งเวลาทบทวนครั้งหน้า:',
                    style: t.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final (recall, label, bg, fg) in [
                        (Recall.again, 'ลืมเลย', k.missTint, k.miss),
                        (Recall.hard, 'เกือบลืม', k.flagTint, k.flag),
                        (Recall.good, 'จำได้', k.passTint, k.pass),
                        (Recall.easy, 'แม่นมาก', k.actionTint, k.action),
                      ]) ...[
                        if (recall != Recall.again) const SizedBox(width: 6),
                        Expanded(
                          child: FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              backgroundColor: bg,
                              foregroundColor: fg,
                              minimumSize: const Size(0, 42),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                            ),
                            onPressed: () => _rate(recall),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
