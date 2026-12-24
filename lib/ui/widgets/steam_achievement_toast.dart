import 'package:material_ui/material_ui.dart';

import '../../state/achievements.dart';
import 'badge_artwork.dart';

/// Steam-style Achievement Unlocked Toast Pop-up.
class SteamAchievementToast extends StatelessWidget {
  const SteamAchievementToast({
    super.key,
    required this.badge,
    required this.onTap,
    required this.onDismiss,
  });

  final EdTechAchievement badge;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(badge.id),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1.0 - t) * 28),
          child: child,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 360),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: badge.isRare ? const Color(0xFFFBBF24) : const Color(0xFF38BDF8),
                width: badge.isRare ? 2.0 : 1.5,
              ),
              boxShadow: [
                const BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10)),
                BoxShadow(
                  color: badge.isRare ? const Color(0x66F59E0B) : const Color(0x4410B981),
                  blurRadius: badge.isRare ? 22 : 18,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BoldGeometricBadge(badgeId: badge.id, unlocked: true, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        badge.rarityTier == AchievementRarityTier.ultraRare
                            ? '🏆 ปลดล็อกตราตำนาน!'
                            : badge.isRare
                                ? '✨ ปลดล็อกตราหายาก!'
                                : 'ปลดล็อกตราแล้ว!',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badge.isRare ? const Color(0xFFFBBF24) : const Color(0xFF38BDF8),
                          letterSpacing: 0.3,
                        ),
                      ),
                      Text(
                        badge.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${badge.tag} • ${badge.rarity} ของผู้สอบ',
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8), size: 18),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'ปิด',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
