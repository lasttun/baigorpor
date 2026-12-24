import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

int streakLevel(int streak) => streak >= 8 ? 4 : streak >= 5 ? 3 : streak >= 3 ? 2 : streak >= 2 ? 1 : 0;

class StreakBadge extends StatelessWidget {
  const StreakBadge({super.key, required this.streak});
  final int streak;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final level = streakLevel(streak);
    final on = streak >= 2;
    final fg = level >= 4 ? k.flag : k.pass;
    return !on
        ? const SizedBox.shrink()
        : Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: k.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: fg, width: 1.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(level >= 3 ? Icons.local_fire_department : Icons.bolt, size: 15, color: fg),
              const SizedBox(width: 4),
              Text('$streak ข้อติด', style: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w700, fontSize: 12.5, color: fg)),
            ]),
          );
  }
}
