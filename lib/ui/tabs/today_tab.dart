import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/ocsc_archetypes.dart';
import '../../state/webbook_links.dart';
import '../widgets/flashcard_popup.dart';
import '../widgets/install_pwa_guide.dart';
import '../widgets/mascot_evolution_dialog.dart';
import '../widgets/ocsc_ring.dart';
import '../widgets/sheets.dart';
import '../widgets/user_avatar.dart';
import '../widgets/wichian_speech_card.dart';

/// BaiKru Prep-inspired Bento Studio Hub for Baigorpor (ใบ ก.พ.).
class TodayTab extends StatelessWidget {
  const TodayTab({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final zero = state.isZeroState;
    final byCat = state.progress.byCategory();
    final answered = state.progress.answeredByCategory();
    final passMarks = state.progress.passMarks(track: state.trackId);
    final dueSrs = state.deck.dueCount(DateTime.now());
    final mistakeCount = state.progress.mistakes().length;
    final archetype = OcscArchetype.resolve(state);

    String? weakestCat;
    double biggestGap = -1;
    for (final cat in Brand.categoryOrder) {
      final gap = (passMarks[cat] ?? 0.6) - (byCat[cat] ?? 0.0);
      if (gap > biggestGap) {
        biggestGap = gap;
        weakestCat = cat;
      }
    }
    final weakestName = state.content.taxonomy.categories[weakestCat] ?? 'จุดอ่อน';
    final todayDone = state.todayAttemptCount();
    final dailyGoal = state.dailyGoalCount;
    final flameStreak = state.dailyFlameStreak();
    final flameLit = state.hasStartedFlameToday();
    final fuel = state.dailyFuel();
    final dailyProgress = dailyGoal == 0 ? 0.0 : (todayDone / dailyGoal).clamp(0.0, 1.0);
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'สวัสดีตอนเช้า'
        : hour < 17
            ? 'สวัสดีตอนบ่าย'
            : 'สวัสดีตอนเย็น';

    // 1. Personal Study Buddy Hero + Track Countdown Card
    final heroHeaderCard = PrepCard(
      padding: const EdgeInsets.all(14),
      borderColor: state.hasExamPass ? k.stamp.withValues(alpha: 0.45) : k.action.withValues(alpha: 0.25),
      accentColor: state.hasExamPass ? k.stamp : k.action,
      onTap: () => showQuickProfileSheet(context, state),
      child: Row(
        children: [
          BuddyDualAvatar(
            state: state,
            onTapUser: () => showQuickProfileSheet(context, state),
            onTapMascot: () => showMascotEvolutionDialog(context, state: state),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$greeting, ${state.currentUser.displayName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleMedium,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusPill('${archetype.iconEmoji} ${archetype.titleTh}', tone: Tone.action),
                    InkWell(
                      onTap: () => showMascotEvolutionDialog(context, state: state),
                      borderRadius: BorderRadius.circular(999),
                      child: StatusPill(state.masteryRankTitle, tone: Tone.stamp),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    InkWell(
                      onTap: () => showOnboardingSheet(context, state),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          'อีก ${state.targetDays} วัน สอบ e-Exam • ${state.currentTrack.label} ▾',
                          style: t.bodySmall?.copyWith(color: k.action, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    if (!state.hasCustomAvatar)
                      InkWell(
                        onTap: () => showQuickProfileSheet(context, state),
                        borderRadius: BorderRadius.circular(6),
                        child: Text(
                          '+ เพิ่มรูปโปรไฟล์',
                          style: t.labelSmall?.copyWith(color: k.stamp, fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // 2. Daily Flame & Motivation Fuel Card
    final dailyFuelCard = PrepCard(
      color: k.surface,
      borderColor: flameLit ? k.flag.withValues(alpha: 0.45) : k.line,
      accentColor: flameLit ? k.flag : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: flameLit ? k.flagTint : k.sunken,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.local_fire_department_rounded,
                  color: flameLit ? k.flag : k.inkMuted,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(fuel.statusHeadline, style: t.titleSmall),
                    Text(fuel.actionHint, style: t.bodySmall?.copyWith(color: k.inkMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              StatusPill(
                flameStreak > 0 ? '🔥 $flameStreak วันติด' : 'รอจุดไฟ',
                tone: flameLit ? Tone.flag : Tone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: dailyProgress.clamp(0.03, 1.0),
              minHeight: 6,
              backgroundColor: k.sunken,
              color: todayDone >= dailyGoal ? k.pass : k.flag,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: k.ground,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 15, color: k.stamp),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '“${fuel.quote}”',
                    style: t.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: k.ink),
                  ),
                ),
                if (todayDone < dailyGoal)
                  TextButton(
                    onPressed: () {
                      if (zero) {
                        state.startDiagnostic();
                      } else if (!state.startConfiguredDrill()) {
                        showPaywallSheet(context, state: state);
                      }
                    },
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: const Text('เติมไฟ →'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    // 3. Recommended Mission Gradient Card (BaiKru Studio Hero)
    final missionHeroCard = PrepPressable(
      onTap: () {
        if (zero) {
          state.startDiagnostic();
        } else if (!state.startDrill(category: weakestCat)) {
          showPaywallSheet(context, state: state);
        }
      },
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [Color(0xFF124EB2), Color(0xFF0F2D5C)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF124EB2).withValues(alpha: 0.22),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final narrow = c.maxWidth < 430;
            final medallion = Tooltip(
              message: 'ดูพัฒนาการน้องวิเชียร',
              child: InkWell(
                onTap: () => showMascotEvolutionDialog(context, state: state),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 72,
                  height: 72,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)]),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      Brand.mascotForRank(state.masteryRank),
                      fit: BoxFit.cover,
                      cacheWidth: 256,
                    ),
                  ),
                ),
              ),
            );
            final copy = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  zero
                      ? 'ยังไม่รู้จุดอ่อนใช่ไหม ${state.currentUser.displayName}?'
                      : '${state.currentUser.displayName} • ภารกิจแนะนำตามน้ำหนักข้อสอบจริง',
                  style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  zero
                      ? 'ทดสอบวัดระดับ 10 ข้อฟรี'
                      : biggestGap > 0
                          ? 'เร่งเก็บ $weakestName อีก +${(biggestGap * 100).ceil()}%'
                          : 'ครบ 3 วงแหวนแล้ว! ทดสอบ Mock เต็มเวลา',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  zero
                      ? 'ประเมินครบทั้ง 3 วงแหวนใน 10 นาที'
                      : 'ชุดฝึกเฉพาะจุด • ${state.drillCountLimit} ข้อ (ตามค่าที่ล็อกไว้)',
                  style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 13),
                ),
              ],
            );
            final cta = FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFBBF24),
                foregroundColor: const Color(0xFF13294B),
              ),
              onPressed: () {
                if (zero) {
                  state.startDiagnostic();
                } else if (!state.startDrill(category: weakestCat)) {
                  showPaywallSheet(context, state: state);
                }
              },
              child: Text(zero ? 'วัดระดับเลย →' : 'เริ่มเลย →'),
            );
            if (narrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [medallion, const SizedBox(width: 14), Expanded(child: copy)]),
                  const SizedBox(height: 14),
                  cta,
                ],
              );
            }
            return Row(
              children: [
                medallion,
                const SizedBox(width: 16),
                Expanded(child: copy),
                const SizedBox(width: 12),
                cta,
              ],
            );
          },
        ),
      ),
    );

    // 5. Prominent Digital Textbook (Webbook) Banner Card
    final webbookCard = PrepCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderColor: k.action.withValues(alpha: 0.35),
      accentColor: k.action,
      onTap: () => WebbookLinks.open(WebbookLinks.baseUrl),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: k.actionTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: k.action.withValues(alpha: 0.2)),
            ),
            child: Icon(Icons.menu_book_rounded, color: k.action, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('ตำราดิจิทัล Webbook', style: t.titleSmall?.copyWith(color: k.action)),
                    const StatusPill('3 เล่ม • 21 บท', tone: Tone.stamp),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'อ่านฟรี 5 บทหลัก • สรุปกฎหมาย 6 ฉบับ & สูตรคิดวิเคราะห์',
                  style: t.bodySmall?.copyWith(color: k.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: () => WebbookLinks.open(WebbookLinks.baseUrl),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              minimumSize: const Size(0, 40),
            ),
            child: const Text('เปิดอ่าน →'),
          ),
        ],
      ),
    );

    // 5b. Quiet Free-Plan Status Strip (non-hardsell Pass discovery)
    final freeRemaining = state.remainingFreeDrillCount();
    final passStatusCard = state.hasExamPass
        ? null
        : PrepCard(
            color: k.surface,
            borderColor: k.line,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => showPaywallSheet(context, state: state),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: k.stampTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.workspace_premium_outlined, color: k.stamp, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'สิทธิ์ทดลองฟรี • เหลือวันนี้ $freeRemaining/${Brand.freeDailyDrillLimit} ข้อ',
                        style: t.labelLarge?.copyWith(color: k.ink),
                      ),
                      Text(
                        'ปลดล็อกไม่จำกัดและ Full e-Exam 100 ข้อได้เมื่อพร้อม',
                        style: t.bodySmall?.copyWith(color: k.inkMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => showPaywallSheet(context, state: state),
                  style: TextButton.styleFrom(
                    foregroundColor: k.stamp,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                  child: const Text('ดูสิทธิ์ →', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          );

    // 4. Daily Review Queue Card
    final queueSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          zero ? 'แนะนำสำหรับวันแรก' : 'คิวทบทวนที่ครบกำหนดวันนี้',
          style: t.labelMedium?.copyWith(color: k.inkMuted),
        ),
        const SizedBox(height: 8),
        PrepCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(k.rLg),
            child: Column(
              children: zero
                  ? [
                      ListTile(
                        title: const Text('1. ทำแบบทดสอบวินิจฉัยจุดอ่อน 10 ข้อ'),
                        subtitle: const Text('รู้ทันทีว่าวิชาไหนต้องซ่อมก่อน'),
                        trailing: const StatusPill('เริ่ม →', tone: Tone.action),
                        onTap: state.startDiagnostic,
                      ),
                      Divider(height: 1, color: k.line),
                      ListTile(
                        title: const Text('2. เปิดสารานุกรม ทริค & คู่มือ ก.พ.'),
                        subtitle: const Text('รวมกลยุทธ์ 180 นาที สูตรลัด กับดักพบบ่อย และตัวบทครบ 3 วิชา'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => state.setTab(2),
                      ),
                    ]
                  : [
                      ListTile(
                        title: const Text('แฟลชการ์ดทบทวนความจำ'),
                        subtitle: const Text('พลิกดูหลักจำ & กฎหมายที่มักเข้าใจผิดแบบป๊อปอัป'),
                        trailing: StatusPill('${dueSrs > 0 ? dueSrs : state.deck.size} ใบ', tone: Tone.flag),
                        onTap: () => showFlashcardPopup(context, state),
                      ),
                      Divider(height: 1, color: k.line),
                      ListTile(
                        title: Text('ฝึกสลับ 3 หมวด (${state.drillCountLimit} ข้อ)'),
                        subtitle: const Text('คละ A1/A2/A3 จากข้อที่อ่อนพร้อมเฉลยทันที'),
                        trailing: const StatusPill('เริ่มฝึก →', tone: Tone.action),
                        onTap: () {
                          if (!state.startInterleavedDrill()) {
                            showPaywallSheet(context, state: state);
                          }
                        },
                      ),
                      Divider(height: 1, color: k.line),
                      ListTile(
                        title: const Text('ล้างตาข้อที่เคยพลาด'),
                        subtitle: const Text('รวมข้อที่พลาด • จัดข้อ "มั่นใจแต่ผิด" ขึ้นทวนก่อน'),
                        trailing: StatusPill('$mistakeCount ข้อ', tone: Tone.miss),
                        onTap: () {
                          if (!state.startMistakeReview()) {
                            showPaywallSheet(context, state: state);
                          }
                        },
                      ),
                    ],
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCol = constraints.maxWidth >= 700;
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
          children: [
            const InstallPwaGuide(),
            if (twoCol) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: heroHeaderCard),
                  const SizedBox(width: 14),
                  Expanded(child: dailyFuelCard),
                ],
              ),
              const SizedBox(height: 12),
              WichianSpeechCard(state: state),
            ] else ...[
              heroHeaderCard,
              const SizedBox(height: 12),
              WichianSpeechCard(state: state),
              const SizedBox(height: 12),
              dailyFuelCard,
            ],
            const SizedBox(height: 16),

            if (zero) ...[
              Text(
                'ยังไม่มีคะแนนตั้งต้น • ทำแบบทดสอบ 10 ข้อเพื่อเปิดสีทั้ง 3 วงแหวน',
                style: t.labelMedium?.copyWith(color: k.inkMuted),
              ),
              const SizedBox(height: 8),
            ],

            // 3 WCAG OCSC Rings with tactile motion
            Row(
              children: [
                for (var idx = 0; idx < Brand.categoryOrder.length; idx++) ...[
                  if (idx > 0) const SizedBox(width: 10),
                  Expanded(
                    child: Builder(builder: (_) {
                      final cat = Brand.categoryOrder[idx];
                      final hasData = !zero && (answered[cat]?.$1 ?? 0) > 0;
                      return PrepEntrance(
                        delay: Duration(milliseconds: 40 * idx),
                        child: OcscRingCard(
                          title: state.content.taxonomy.categories[cat] ?? cat,
                          score: byCat[cat] ?? 0,
                          passMark: passMarks[cat] ?? 0.6,
                          hasData: hasData,
                          onTap: () {
                            if (!state.startDrill(category: cat)) {
                              showPaywallSheet(context, state: state);
                            }
                          },
                        ),
                      );
                    }),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),

            if (twoCol) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: missionHeroCard),
                  const SizedBox(width: 14),
                  Expanded(flex: 5, child: queueSection),
                ],
              ),
              const SizedBox(height: 14),
              webbookCard,
              if (passStatusCard != null) ...[
                const SizedBox(height: 12),
                passStatusCard,
              ],
            ] else ...[
              missionHeroCard,
              const SizedBox(height: 14),
              webbookCard,
              if (passStatusCard != null) ...[
                const SizedBox(height: 12),
                passStatusCard,
              ],
              const SizedBox(height: 18),
              queueSection,
            ],
          ],
        );
      },
    );
  }
}
