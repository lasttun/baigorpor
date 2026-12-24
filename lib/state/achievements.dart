import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

/// Four Educational Technology (Learning Science) pillars for Steam-style badges.
enum AchievementCategory {
  meta('รู้ตัว & มั่นใจ'),
  srs('แฟลชการ์ดทวนจำ'),
  mastery('เชี่ยวชาญรายบท'),
  pacing('คุมเวลา & สอบจริง');

  const AchievementCategory(this.label);
  final String label;
}

/// Steam-style rarity tiers derived from global cohort unlock percentage.
enum AchievementRarityTier {
  ultraRare('ตำนาน (<5%)'),
  rare('หายาก (<15%)'),
  uncommon('น่าภูมิใจ'),
  common('พื้นฐาน');

  const AchievementRarityTier(this.label);
  final String label;
}

/// Static definition of an EdTech-grounded Steam-style badge.
class EdTechAchievement {
  const EdTechAchievement({
    required this.id,
    required this.category,
    required this.tag,
    required this.title,
    required this.description,
    required this.rarity,
    required this.max,
    required this.icon,
    required this.bgColor,
    required this.ringColor,
  });

  final String id;
  final AchievementCategory category;
  final String tag;
  final String title;
  final String description;
  final String rarity;
  final int max;
  final IconData icon;
  final Color bgColor;
  final Color ringColor;

  double get rarityPercent => double.tryParse(rarity.replaceAll('%', '').trim()) ?? 50.0;

  AchievementRarityTier get rarityTier {
    final pct = rarityPercent;
    if (pct < 5.0) return AchievementRarityTier.ultraRare;
    if (pct < 15.0) return AchievementRarityTier.rare;
    if (pct < 35.0) return AchievementRarityTier.uncommon;
    return AchievementRarityTier.common;
  }

  bool get isRare => rarityPercent < 15.0;
}

/// Live progress snapshot for a single badge.
class AchievementProgress {
  const AchievementProgress({
    required this.badge,
    required this.current,
  });

  final EdTechAchievement badge;
  final int current;

  bool get unlocked => current >= badge.max;
  int get clamped => current.clamp(0, badge.max);
  double get fraction => badge.max == 0 ? 1.0 : (clamped / badge.max);
}

/// Evaluates all 12 EdTech achievements from learner activity in [Progress].
class AchievementEngine {
  static const List<EdTechAchievement> catalog = [
    // 1. Metacognition & Calibration
    EdTechAchievement(
      id: 'meta_baseline',
      category: AchievementCategory.meta,
      tag: 'วัดระดับตั้งต้น',
      title: 'รู้ระดับตัวเอง',
      description: 'ทำข้อสอบวัดระดับหรือโหมดฝึกอย่างน้อย 1 ข้อเพื่อสร้าง Baseline',
      rarity: '71.0%',
      max: 1,
      icon: Icons.eco_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFF10B981),
    ),
    EdTechAchievement(
      id: 'meta_calibrated',
      category: AchievementCategory.meta,
      tag: 'แม่นมั่นใจจริง',
      title: 'รู้จริงไม่เดาสุ่ม',
      description: 'ตอบถูกพร้อมเลือกความมั่นใจ 🎯 มั่นใจ ต่อเนื่อง 5 ข้อ',
      rarity: '18.4%',
      max: 5,
      icon: Icons.bolt_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFF10B981),
    ),
    EdTechAchievement(
      id: 'meta_hyper',
      category: AchievementCategory.meta,
      tag: 'แก้จุดจำผิด',
      title: 'นักล่าจุดพลาด',
      description: 'แก้โจทย์ที่เคย "มั่นใจแต่ผิด" จนตอบถูกได้สำเร็จในรอบถัดไป',
      rarity: '11.6%',
      max: 1,
      icon: Icons.gps_fixed_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFFEF4444),
    ),

    // 2. Spaced Repetition & Retrieval Practice
    EdTechAchievement(
      id: 'srs_recall',
      category: AchievementCategory.srs,
      tag: 'ฝึกนึกจำ',
      title: 'ดึงความจำครั้งแรก',
      description: 'ทบทวนแฟลชการ์ดโดยนึกคำตอบก่อนพลิกดูเฉลย 1 ใบ',
      rarity: '49.2%',
      max: 1,
      icon: Icons.pets_rounded,
      bgColor: Color(0xFF3B82F6),
      ringColor: Color(0xFF93C5FD),
    ),
    EdTechAchievement(
      id: 'srs_spacing',
      category: AchievementCategory.srs,
      tag: 'จำได้จริง SM-2',
      title: 'ทวนซ้ำตามจังหวะสมอง',
      description: 'จำหลักจากแฟลชการ์ดได้จริงครบ 5 ใบ (กด "จำได้" ไม่ซ้ำใบเดิม)',
      rarity: '16.8%',
      max: 5,
      icon: Icons.local_fire_department_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFFF59E0B),
    ),
    EdTechAchievement(
      id: 'srs_interleave',
      category: AchievementCategory.srs,
      tag: 'สลับครบ 3 วิชา',
      title: 'ฝึกสลับหมวด',
      description: 'ฝึกทำข้อสอบครบทั้ง 3 กลุ่มวิชา (คิดวิเคราะห์ / อังกฤษ / กฎหมาย ก.พ.)',
      rarity: '13.5%',
      max: 3,
      icon: Icons.view_in_ar_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFF3B82F6),
    ),

    // 3. Mastery Learning & Evidence-Based
    EdTechAchievement(
      id: 'mast_law',
      category: AchievementCategory.mastery,
      tag: 'อ้างอิงตัวบท',
      title: 'อ้างอิงตัวบทกฎหมาย',
      description: 'เปิดอ่านตัวบทกฎหมาย สูตรลัด หรือสารานุกรม ทริค & คู่มือ ครบ 5 ครั้ง',
      rarity: '8.9%',
      max: 5,
      icon: Icons.balance_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFFF59E0B),
    ),
    EdTechAchievement(
      id: 'mast_gate',
      category: AchievementCategory.mastery,
      tag: 'ผ่านเกณฑ์ 3 ด่าน',
      title: 'ผ่านเกณฑ์ระดับชั้น',
      description: 'ทำคะแนนเฉลี่ยครบเกณฑ์ ป.ตรี/ป.โท ทั้ง 3 หมวด (อย่างน้อยวิชาละ 10 ข้อ หรือผ่าน Mock 30+)',
      rarity: '22.1%',
      max: 3,
      icon: Icons.verified_rounded,
      bgColor: Color(0xFF3B82F6),
      ringColor: Color(0xFF93C5FD),
    ),
    EdTechAchievement(
      id: 'mast_remediate',
      category: AchievementCategory.mastery,
      tag: 'ซ่อมจุดอ่อนสำเร็จ',
      title: 'ปิดจุดบอดถาวร',
      description: 'ตอบถูกแก้ตัวในข้อที่เคยพลาดหรือหัวข้อจุดอ่อนสะสมครบ 5 ข้อ',
      rarity: '7.4%',
      max: 5,
      icon: Icons.trending_up_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFF10B981),
    ),

    // 4. Transfer & Exam Pacing
    EdTechAchievement(
      id: 'pace_fluency',
      category: AchievementCategory.pacing,
      tag: 'สปีดทันสนามจริง',
      title: 'คุมจังหวะไร้ Time-Trap',
      description: 'ตอบถูกต่อเนื่อง 10 ข้อโดยใช้เวลาจับจริงไม่เกิน 90 วินาที/ข้อ',
      rarity: '9.4%',
      max: 10,
      icon: Icons.speed_rounded,
      bgColor: Color(0xFFEF4444),
      ringColor: Color(0xFFFCA5A5),
    ),
    EdTechAchievement(
      id: 'pace_eexam',
      category: AchievementCategory.pacing,
      tag: 'จำลองสนามจริง',
      title: 'พิชิตสนาม e-Exam',
      description: 'สอบจำลองจับเวลาจริง (30+ ข้อ) ผ่านเกณฑ์ทั้ง 3 หมวดในครั้งเดียว',
      rarity: '12.4%',
      max: 1,
      icon: Icons.emoji_events_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFFF59E0B),
    ),
    EdTechAchievement(
      id: 'pace_platinum',
      category: AchievementCategory.pacing,
      tag: 'พิชิตครบทุกเควส',
      title: 'ใบ ก.พ. 100% (Platinum)',
      description: 'ปลดล็อกตราความสำเร็จครบทั้ง 11 เหรียญก่อนหน้า',
      rarity: '1.3%',
      max: 11,
      icon: Icons.workspace_premium_rounded,
      bgColor: Color(0xFF1E293B),
      ringColor: Color(0xFFE2E8F0),
    ),
  ];

  static List<AchievementProgress> evaluate({
    required ContentBundle content,
    required Progress progress,
    required List<Attempt> attempts,
    required List<ExamResult> results,
    required String trackId,
    required int srsReviews,
    required int lawConsults,
    int? srsRecalledCards,
    Map<String, String>? cohortRarity,
  }) {
    final itemMap = {for (final i in content.items) i.id: i};
    final passMarks = progress.passMarks(track: trackId);

    // 1. Baseline assessment
    final baseline = attempts.isNotEmpty ? 1 : 0;

    // 2. Confidence Calibration: max consecutive correct + Confidence.sure
    var maxSureStreak = 0;
    var curSureStreak = 0;
    for (final a in attempts) {
      if (a.correct && a.confidence == Confidence.sure) {
        curSureStreak++;
        if (curSureStreak > maxSureStreak) maxSureStreak = curSureStreak;
      } else if (!a.correct) {
        curSureStreak = 0;
      }
    }

    // 3. Hypercorrection + Weak-spot Remediation (monotonic: never regresses!)
    final sureMissedIds = <String>{};
    final hypercorrectedIds = <String>{};
    final everMissedIds = <String>{};
    final weakClusterIds = {
      for (final f in progress.focus(n: 3)) f.cluster.id,
      for (final c in progress.clusters())
        if (progress.status(c) == ClusterStatus.weak) c.cluster.id,
    };
    final remediatedItemIds = <String>{};

    for (final a in attempts) {
      final item = itemMap[a.itemId];
      if (!a.correct) {
        everMissedIds.add(a.itemId);
        if (item?.cluster != null) {
          weakClusterIds.add(item!.cluster!);
        }
        if (a.confidence == Confidence.sure) {
          sureMissedIds.add(a.itemId);
        }
      } else {
        if (sureMissedIds.contains(a.itemId)) {
          hypercorrectedIds.add(a.itemId);
        }
        final cl = item?.cluster;
        if (everMissedIds.contains(a.itemId) || (cl != null && weakClusterIds.contains(cl))) {
          remediatedItemIds.add(a.itemId);
        }
      }
    }

    // 4. Interleaved: distinct OCSC categories attempted (A1, A2, A3)
    final catsDone = <String>{};
    for (final a in attempts) {
      final cat = itemMap[a.itemId]?.category;
      if (cat != null) catsDone.add(cat);
    }

    // 5. Mastery gates cleared: require >= 10 answered per category (or passed full/mini mock >= 30)
    final seals = progress.seals(track: trackId, minAnswered: 10);
    var gatesCleared = seals.values.where((s) => s == SealState.cleared).length;
    final passedFullOrMiniMock = results.any((r) => r.total >= 30 && r.passesGates(passMarks));
    if (passedFullOrMiniMock) {
      gatesCleared = 3;
    }

    // 6. Cognitive Fluency: max consecutive timed correct attempts within <= 90s
    var maxFluentStreak = 0;
    var curFluentStreak = 0;
    for (final a in attempts) {
      if (a.seconds == null) continue;
      if (a.correct && a.seconds! <= 90) {
        curFluentStreak++;
        if (curFluentStreak > maxFluentStreak) maxFluentStreak = curFluentStreak;
      } else {
        curFluentStreak = 0;
      }
    }

    // 7. Spaced repetition: distinguish first card review vs genuine SM-2 recall mastery
    final effectiveSpacingCards = srsRecalledCards ?? srsReviews;
    final firstRecallDone = (srsReviews > 0 || effectiveSpacingCards > 0) ? 1 : 0;

    final values = <String, int>{
      'meta_baseline': baseline,
      'meta_calibrated': maxSureStreak,
      'meta_hyper': hypercorrectedIds.length,
      'srs_recall': firstRecallDone,
      'srs_spacing': effectiveSpacingCards,
      'srs_interleave': catsDone.length,
      'mast_law': lawConsults,
      'mast_gate': gatesCleared,
      'mast_remediate': remediatedItemIds.length,
      'pace_fluency': maxFluentStreak,
      'pace_eexam': passedFullOrMiniMock ? 1 : 0,
    };

    final list = <AchievementProgress>[];
    var unlockedNonPlat = 0;
    for (final b in catalog) {
      if (b.id == 'pace_platinum') continue;
      final resolved = _withRarity(b, cohortRarity);
      final p = AchievementProgress(badge: resolved, current: values[b.id] ?? 0);
      if (p.unlocked) unlockedNonPlat++;
      list.add(p);
    }
    final plat = _withRarity(catalog.last, cohortRarity);
    list.add(AchievementProgress(badge: plat, current: unlockedNonPlat));
    return list;
  }

  static EdTechAchievement _withRarity(
    EdTechAchievement b,
    Map<String, String>? cohortRarity,
  ) {
    final override = cohortRarity?[b.id];
    if (override == null || override.trim().isEmpty) return b;
    return EdTechAchievement(
      id: b.id,
      category: b.category,
      tag: b.tag,
      title: b.title,
      description: b.description,
      rarity: override,
      max: b.max,
      icon: b.icon,
      bgColor: b.bgColor,
      ringColor: b.ringColor,
    );
  }
}
