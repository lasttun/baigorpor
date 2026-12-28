import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/entitlement.dart';
import 'screens/profile_screen.dart';
import 'tabs/laws_tab.dart';
import 'tabs/practice_tab.dart';
import 'tabs/progress_tab.dart';
import 'tabs/today_tab.dart';
import 'widgets/sheets.dart';
import 'widgets/steam_achievement_toast.dart';
import 'widgets/user_avatar.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  bool _sidebarCollapsed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePendingPaywall());
  }

  void _consumePendingPaywall() {
    if (!mounted) return;
    final raw = widget.state.takePendingPaywallPlan();
    if (raw == null || widget.state.hasExamPass) return;
    final tier = switch (raw) {
      'sprint30' => ExamPassTier.sprint30,
      'season180' => ExamPassTier.season180,
      _ => ExamPassTier.annual365,
    };
    showPaywallSheet(context, state: widget.state, initialTier: tier);
  }

  static const _tabs = [
    (Icons.schedule_rounded, 'วันนี้'),
    (Icons.play_arrow_rounded, 'คลังฝึก'),
    (Icons.menu_book_rounded, 'ทริค & คู่มือ'),
    (Icons.person_rounded, 'ฉัน'),
  ];

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final k = PrepTokens.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 780;
    final focusMode = state.isFocusQuizActive;

    final body = switch (state.currentTab) {
      0 => TodayTab(state: state),
      1 => PracticeTab(state: state),
      2 => LawsTab(state: state),
      _ => ProgressTab(state: state),
    };

    final trackLabel = '${state.currentTrack.label} • '
        '${(state.currentTrack.passMarks['A1']! * 100).round()}/'
        '${(state.currentTrack.passMarks['A2']! * 100).round()}/'
        '${(state.currentTrack.passMarks['A3']! * 100).round()}';
    final flameStreak = state.dailyFlameStreak();
    final flameLit = state.hasStartedFlameToday();

    return Scaffold(
      body: Stack(
        children: [
          Row(
            children: [
              if (wide && !focusMode)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  clipBehavior: Clip.hardEdge,
                  width: _sidebarCollapsed ? 74 : 222,
                  decoration: BoxDecoration(
                    color: k.surface,
                    border: Border(right: BorderSide(color: k.line)),
                  ),
                  child: SafeArea(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = _sidebarCollapsed || constraints.maxWidth < 170;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(compact ? 12 : 14, 14, compact ? 12 : 14, 12),
                              child: compact
                                  ? Center(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.asset(Brand.logoBadgeAsset, width: 38, height: 38, fit: BoxFit.cover),
                                      ),
                                    )
                                  : Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: k.actionTint,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: k.action.withValues(alpha: 0.22)),
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(9),
                                            child: Image.asset(Brand.logoBadgeAsset, width: 36, height: 36, fit: BoxFit.cover),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${Brand.appName} • ${Brand.thaiName}',
                                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: k.action),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                Text(trackLabel, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                            Divider(height: 1, color: k.line),
                            const SizedBox(height: 8),
                            for (var i = 0; i < _tabs.length; i++)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                child: Tooltip(
                                  message: compact ? _tabs[i].$2 : '',
                                  child: InkWell(
                                    onTap: () => state.setTab(i),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: compact ? 0 : 12,
                                        vertical: 11,
                                      ),
                                      decoration: BoxDecoration(
                                        color: state.currentTab == i ? k.action : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: compact
                                          ? Center(
                                              child: Icon(
                                                _tabs[i].$1,
                                                color: state.currentTab == i ? k.onAction : k.inkMuted,
                                              ),
                                            )
                                          : Row(
                                              children: [
                                                Icon(
                                                  _tabs[i].$1,
                                                  color: state.currentTab == i ? k.onAction : k.inkMuted,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Text(
                                                    _tabs[i].$2,
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.w600,
                                                      color: state.currentTab == i ? k.onAction : k.inkMuted,
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            const Spacer(),
                            Divider(height: 1, color: k.line),
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Tooltip(
                                message: _sidebarCollapsed ? 'ขยายเมนู' : 'ยุบเมนู',
                                child: InkWell(
                                  onTap: () => setState(() => _sidebarCollapsed = !_sidebarCollapsed),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: k.ground,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: compact
                                        ? Center(child: Icon(Icons.keyboard_double_arrow_right_rounded, size: 20, color: k.inkMuted))
                                        : Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.keyboard_double_arrow_left_rounded, size: 18, color: k.inkMuted),
                                              const SizedBox(width: 6),
                                              Text('ยุบเมนู', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: k.inkMuted)),
                                            ],
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    if (!focusMode)
                      Container(
                      color: k.surface.withValues(alpha: 0.94),
                      child: SafeArea(
                        top: true,
                        bottom: false,
                        left: !wide,
                        right: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: k.line)),
                          ),
                          child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (!wide)
                              Flexible(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.asset(Brand.logoBadgeAsset, width: 28, height: 28, fit: BoxFit.cover),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        Brand.thaiName,
                                        style: Theme.of(context).textTheme.titleSmall,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                            const Spacer(),
                            Tooltip(
                              message: flameLit
                                  ? 'จุดไฟวันนี้แล้ว (${state.todayAttemptCount()}/${state.dailyGoalCount} ข้อ)'
                                  : 'ทำโจทย์วันนี้เพื่อต่อไฟประจำวัน',
                              child: StatusPill(
                                flameStreak > 0 ? '🔥 $flameStreak วัน' : '🔥 ${state.todayAttemptCount()}/${state.dailyGoalCount}',
                                tone: flameLit ? Tone.flag : Tone.neutral,
                              ),
                            ),
                            if (wide) ...[
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () => showOnboardingSheet(context, state),
                                child: const Text('ตั้งเป้าหมาย'),
                              ),
                            ],
                            const SizedBox(width: 8),
                            Tooltip(
                              message: state.hasExamPass ? 'สถานะบัญชี Baigorpor Pass' : 'ดูแพ็กเกจ Baigorpor Pass',
                              child: InkWell(
                                onTap: () => state.hasExamPass
                                    ? Navigator.of(context).push(
                                        MaterialPageRoute(builder: (_) => ProfileScreen(state: state)),
                                      )
                                    : showPaywallSheet(context, state: state),
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  height: 30,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: state.hasExamPass ? k.passTint : k.stampTint,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: (state.hasExamPass ? k.pass : k.stamp).withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        state.hasExamPass
                                            ? Icons.verified_outlined
                                            : Icons.workspace_premium_outlined,
                                        size: 14,
                                        color: state.hasExamPass ? k.pass : k.stamp,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Pass',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: state.hasExamPass ? k.pass : k.stamp,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: 'โปรไฟล์และบัญชี',
                              child: InkWell(
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => ProfileScreen(state: state)),
                                ),
                                borderRadius: BorderRadius.circular(999),
                                child: UserAvatar(state: state, radius: 16),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ),
                    ),
                    Expanded(
                      child: SafeArea(
                        // During focusMode (drill / diagnostic / mock exam), the shell
                        // header and bottom nav are hidden, so this SafeArea protects
                        // the quiz controls from iPhone Dynamic Island / Notch / Home
                        // Indicator, Android edge-to-edge bars, and iOS PWA cutouts.
                        top: focusMode,
                        bottom: focusMode || wide,
                        left: !wide || focusMode,
                        right: true,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 920),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              switchInCurve: Curves.easeOut,
                              switchOutCurve: Curves.easeIn,
                              child: KeyedSubtree(
                                key: ValueKey(state.currentTab),
                                child: body,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (state.pendingToasts.isNotEmpty && !focusMode)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                bottom: wide,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: wide ? Alignment.bottomRight : Alignment.bottomCenter,
                    child: SteamAchievementToast(
                      badge: state.pendingToasts.first,
                      onTap: () {
                        state.dismissToast();
                        state.setTab(3);
                      },
                      onDismiss: state.dismissToast,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: (wide || focusMode)
          ? null
          : NavigationBar(
              selectedIndex: state.currentTab,
              onDestinationSelected: state.setTab,
              backgroundColor: k.surface,
              destinations: [
                for (final (icon, label) in _tabs) NavigationDestination(icon: Icon(icon), label: label),
              ],
            ),
    );
  }
}
