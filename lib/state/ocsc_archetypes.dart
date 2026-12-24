import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'edtech_metrics.dart';

/// Persona/Archetype resolved deterministically from OCSC 3-gate strengths,
/// confidence calibration, and response speed.
@immutable
class OcscArchetype {
  const OcscArchetype({
    required this.id,
    required this.titleTh,
    required this.badgeLabel,
    required this.tagline,
    required this.iconEmoji,
    required this.accentColor,
  });

  final String id;
  final String titleTh;
  final String badgeLabel;
  final String tagline;
  final String iconEmoji;
  final Color accentColor;

  static const OcscArchetype newcomer = OcscArchetype(
    id: 'newcomer',
    titleTh: 'ว่าที่ข้าราชการป้ายแดง',
    badgeLabel: 'NEW CHALLENGER',
    tagline: 'ทำโจทย์ตั้งต้น 10 ข้อเพื่อค้นหาสายจุดแข็งเฉพาะตัวของคุณ',
    iconEmoji: '🌱',
    accentColor: Color(0xFF124EB2),
  );

  static OcscArchetype resolve(AppState state) {
    if (state.attempts.isEmpty) return newcomer;
    final byCat = state.progress.byCategory();
    final a1 = byCat['A1'] ?? 0.0;
    final a2 = byCat['A2'] ?? 0.0;
    final a3 = byCat['A3'] ?? 0.0;
    final cal = state.calibrationReport;
    final flu = state.fluencyReport;

    final passMarks = state.progress.passMarks(track: state.trackId);
    final clearedAll = a1 >= (passMarks['A1'] ?? 0.6) &&
        a2 >= (passMarks['A2'] ?? 0.5) &&
        a3 >= (passMarks['A3'] ?? 0.6);

    if (clearedAll && state.attempts.length >= 25) {
      return const OcscArchetype(
        id: 'balanced_master',
        titleTh: 'ข้าราชการสายสมดุลครบ 3 ด่าน',
        badgeLabel: 'ALL-ROUNDER',
        tagline: 'ผ่านเกณฑ์ทั้งคิดวิเคราะห์ อังกฤษ และกฎหมาย พร้อมลงสนามจริง',
        iconEmoji: '👑',
        accentColor: Color(0xFFD97706),
      );
    }

    if (flu.timedCount >= 5 && flu.averageSeconds <= 55 && flu.fluentRatio >= 0.85) {
      return const OcscArchetype(
        id: 'speed_runner',
        titleTh: 'นักทำข้อสอบสายสปีด',
        badgeLabel: 'SPEED TACTICIAN',
        tagline: 'บริหารเวลา 180 นาทีได้ไวเฉียบ แทบไม่ติดกับดักเสียเวลา',
        iconEmoji: '⚡',
        accentColor: Color(0xFF0284C7),
      );
    }

    if (cal.tendency == CalibrationTendency.wellCalibrated && cal.totalRated >= 5) {
      return const OcscArchetype(
        id: 'calibrated_strategist',
        titleTh: 'จอมแม่นเกณฑ์รู้จุดตัวเอง',
        badgeLabel: 'HIGH CALIBRATION',
        tagline: 'ประเมินความมั่นใจตัวเองแม่นยำ รู้ว่าข้อไหนชัวร์หรือควรข้าม',
        iconEmoji: '🎯',
        accentColor: Color(0xFF1B4D3E),
      );
    }

    if (a3 >= a1 && a3 >= a2 && a3 >= 0.55) {
      return const OcscArchetype(
        id: 'statute_guardian',
        titleTh: 'ผู้พิทักษ์ตัวบทกฎหมาย ก.พ.',
        badgeLabel: 'LAW GUARDIAN',
        tagline: 'แม่น พ.ร.บ. ระเบียบราชการ และจุดหลอกทางปกครอง',
        iconEmoji: '⚖️',
        accentColor: Color(0xFF1B4D3E),
      );
    }

    if (a2 >= a1 && a2 >= a3 && a2 >= 0.50) {
      return const OcscArchetype(
        id: 'bilingual_diplomat',
        titleTh: 'นักการทูตสายภาษาอังกฤษ',
        badgeLabel: 'ENGLISH SPECIALIST',
        tagline: 'เก็บคะแนนภาค ก. ภาษาอังกฤษได้อย่างมั่นใจ',
        iconEmoji: '🌐',
        accentColor: Color(0xFFD97706),
      );
    }

    return const OcscArchetype(
      id: 'logic_architect',
      titleTh: 'จอมวางแผนคิดวิเคราะห์',
      badgeLabel: 'ANALYTICAL MIND',
      tagline: 'ถนัดตาราง อนุกรม ตรรกะ และการคำนวณเชิงวิเคราะห์',
      iconEmoji: '🧠',
      accentColor: Color(0xFF124EB2),
    );
  }

  static String gradeLabel(double ratio) {
    final pct = ratio * 100;
    if (pct >= 80) return 'RANK SSS';
    if (pct >= 70) return 'RANK A';
    if (pct >= 60) return 'RANK B';
    return 'RANK C';
  }
}
