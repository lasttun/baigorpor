import 'app_state.dart';

/// A single warm, personalized encouragement message from the Clay 3D Wichian Maat companion.
class WichianQuote {
  const WichianQuote({
    required this.tag,
    required this.message,
  });

  final String tag;
  final String message;
}

/// Generates context-aware, empathetic Thai encouragement messages so learners
/// feel accompanied throughout their OCSC exam preparation.
class WichianCompanion {
  const WichianCompanion._();

  static String _friendlyName(AppState state) {
    final raw = state.currentUser.displayName.trim();
    if (raw.isEmpty ||
        raw == 'ผู้เตรียมสอบ ก.พ.' ||
        raw == 'ผู้เตรียมสอบ (Guest)') {
      return 'เพื่อนเรา';
    }
    return raw;
  }

  /// Returns a prioritized playlist of encouragement messages matching the
  /// learner's current progress, time of day, streak, and SRS queue.
  static List<WichianQuote> playlist(AppState state, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final name = _friendlyName(state);
    final zero = state.isZeroState;
    final todayDone = state.todayAttemptCount();
    final goal = state.dailyGoalCount;
    final streak = state.dailyFlameStreak();
    final dueSrs = state.deck.dueCount(clock);
    final rank = state.masteryRank;
    final daysLeft = state.targetDays;

    final out = <WichianQuote>[];

    if (zero) {
      out.add(
        WichianQuote(
          tag: 'ก้าวแรกไปด้วยกัน',
          message:
              'สวัสดี $name เราคือวิเชียร เพื่อนร่วมติว ก.พ. ของคุณเอง วันนี้เริ่มลอง 10 ข้อแรกเบาๆ เพื่อดูพื้นฐานไปด้วยกันนะ ไม่ต้องกังวลว่าจะถูกหมดตั้งแต่ครั้งแรก',
        ),
      );
      out.add(
        const WichianQuote(
          tag: 'ค่อยๆ เติบโต',
          message:
              'ทุกคนที่สอบผ่านภาค ก. ล้วนเคยเปิดหน้าแรกแบบวันนี้มาก่อน ขอแค่เริ่มข้อแรกด้วยกัน วันละนิดก็พาเข้าใกล้ชุดข้าราชการได้จริง',
        ),
      );
    } else if (todayDone >= goal) {
      out.add(
        WichianQuote(
          tag: 'ครบเป้าวันนี้แล้ว',
          message:
              'เก่งมาก $name วันนี้เก็บครบ $todayDone ข้อตามเป้าแล้ว พักสายตา จิบน้ำ หรือทวนชิลๆ ต่อได้ตามสบายเลยนะ เราคอยเป็นกำลังใจให้อยู่ตรงนี้',
        ),
      );
    } else if (streak >= 2) {
      out.add(
        WichianQuote(
          tag: 'รักษาวินัย $streak วันติด',
          message:
              'ต่อเนื่องมา $streak วันแล้วนะ $name ความสม่ำเสมอวันละนิดแบบนี้แหละที่ทำให้เข้าห้องสอบจริงแบบไม่ลน วันนี้เหลืออีกเพียง ${goal - todayDone} ข้อก็ครบเป้าแล้ว',
        ),
      );
    } else if (todayDone == 0) {
      if (clock.hour < 12) {
        out.add(
          WichianQuote(
            tag: 'ทักทายยามเช้า',
            message:
                'อรุณสวัสดิ์ $name ก่อนเริ่มภารกิจวันนี้ ลองวอร์มสมองด้วยกันสัก $goal ข้อไหม เดี๋ยวข้อไหนพลาดเราช่วยจดไว้ให้ทบทวนเอง',
          ),
        );
      } else if (clock.hour < 17) {
        out.add(
          WichianQuote(
            tag: 'พักติวยามบ่าย',
            message:
                'บ่ายนี้เป็นยังไงบ้าง $name ถ้าพอมีเวลาว่าง 5 นาที มาหยิบโจทย์ทำสักชุดด้วยกันนะ ทำทีละน้อยสม่ำเสมอกว่าอัดทีเดียวตอนดึกเยอะเลย',
          ),
        );
      } else {
        out.add(
          WichianQuote(
            tag: 'ติวเบาๆ ยามเย็น',
            message:
                'เหนื่อยมาทั้งวันแล้วนะ $name ลองทบทวนสบายๆ สักไม่กี่ข้อก่อนพักผ่อน ให้สมองได้จัดระเบียบความรู้ไว้ใช้งานต่อพรุ่งนี้',
          ),
        );
      }
    }

    if (dueSrs >= 3) {
      out.add(
        WichianQuote(
          tag: 'ช่วยทบทวนความจำ',
          message:
              'มีจุดพลาดเก่า $dueSrs เรื่องกำลังสุกงอมพอดีเลย $name แวะทวน 2 นาทีตอนนี้จะช่วยย้ายจากความจำระยะสั้นไปเป็นความจำระยะยาวได้ดีมาก',
        ),
      );
    }

    if (daysLeft <= 14) {
      out.add(
        WichianQuote(
          tag: 'โค้งสุดท้าย $daysLeft วัน',
          message:
              'เหลืออีก $daysLeft วันก่อนลงสนามจริงแล้วนะ $name ช่วงนี้ไม่จำเป็นต้องฝืนจำของใหม่เยอะเกินไป เน้นทวนข้อผิดซ้ำและคุมเวลาให้ชัวร์ก็พอ',
        ),
      );
    }

    if (rank >= 4) {
      out.add(
        WichianQuote(
          tag: 'ว่าที่ข้าราชการ',
          message:
              'พื้นฐานผ่านเกณฑ์ครบทั้ง 3 หมวดแล้ว ภูมิใจในตัวเองได้เลย $name รักษาจังหวะการฝึกแบบนี้ไว้แล้วไปเก็บสนาม Mock 100 ด้วยกันนะ',
        ),
      );
    }

    if ((rank == 3 || rank == 4) && !state.hasExamPass) {
      out.add(
        WichianQuote(
          tag: 'อีกก้าวสู่ Lv.5 มงกุฎ',
          message:
              'ใกล้ครบคอลเลกชันน้องวิเชียรแล้วนะ $name สะสมความแม่นยำ 3 ด่านให้มั่นคงแล้วลองดูตัวอย่างรายงานสนามเต็ม 100 ข้อไว้เตรียมพร้อมได้นะ',
        ),
      );
    }

    // Evergreen study-buddy encouragements so tapping always feels warm & fresh.
    out.addAll([
      WichianQuote(
        tag: 'เพื่อนร่วมทาง',
        message:
            'ทุกข้อที่ตอบผิดในวันนี้ คือคะแนนฟรีที่ $name จะเก็บได้ในวันสอบจริง ดีใจที่เห็นกลับมาฝึกด้วยกันนะ',
      ),
      WichianQuote(
        tag: 'ไม่กดดันตัวเอง',
        message:
            'วันไหนล้าหรือหัวไม่แล่น ทำแค่ 5 ข้อเพื่อรักษาความต่อเนื่องก็ถือว่าชนะแล้ว $name ไม่ต้องสมบูรณ์แบบทุกวันก็ได้',
      ),
      WichianQuote(
        tag: 'ก.พ. อยู่ใกล้แค่เอื้อม',
        message:
            'ข้อสอบ ก.พ. ไม่ได้วัดว่าใครท่องเก่งที่สุดในคืนเดียว แต่วัดว่าใครเข้าใจหลักคิดและไม่ถอดใจก่อน เราจะเดินไปจนวันประกาศผลกับ $name นะ',
      ),
      WichianQuote(
        tag: 'จับจังหวะห้องสอบ',
        message:
            'เวลาเจอโจทย์คำนวณหรือเงื่อนไขที่ดูยาว อย่าเพิ่งตกใจนะ $name ลองตัดตัวเลือกที่ขัดแย้งออกก่อน โอกาสถูกจะพุ่งขึ้นทันที',
      ),
    ]);

    return out;
  }
}
