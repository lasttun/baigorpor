import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../brand.dart';
import 'app_state.dart';
import 'edtech_metrics.dart';

enum DiagnosisActionKind {
  drillCluster,
  drillCategory,
  retryWrongItems,
  mistakeReview,
  fluencyDrill,
  flashcards,
  startMock,
  configuredDrill,
}

class DiagnosisAction {
  const DiagnosisAction({
    required this.label,
    required this.kind,
    this.category,
    this.clusterId,
    this.customItems = const [],
  });

  final String label;
  final DiagnosisActionKind kind;
  final String? category;
  final String? clusterId;
  final List<Item> customItems;
}

class DiagnosisChapter {
  const DiagnosisChapter({
    required this.badge,
    required this.headline,
    required this.paragraphs,
    required this.tone,
    required this.icon,
    this.callout,
    this.action,
  });

  final String badge;
  final String headline;
  final List<String> paragraphs;
  final Tone tone;
  final IconData icon;
  final String? callout;
  final DiagnosisAction? action;
}

class ExamDiagnosisReport {
  const ExamDiagnosisReport({
    required this.reportTitle,
    required this.subtitle,
    required this.verdictLabel,
    required this.verdictTone,
    required this.executiveSummary,
    required this.statsChips,
    required this.chapters,
  });

  final String reportTitle;
  final String subtitle;
  final String verdictLabel;
  final Tone verdictTone;
  final String executiveSummary;
  final List<(String label, String value)> statsChips;
  final List<DiagnosisChapter> chapters;
}

/// Deterministic narrative coach that transforms quantitative exam, Bayesian,
/// pacing, error-pattern, and calibration signals into warm, mentor-grade Thai prose
/// at zero external AI cost.
class ExamDiagnosisNarrator {
  const ExamDiagnosisNarrator._();

  static const int _ocscRealSecondsPerQuestion = 108; // 180 mins / 100 questions

  /// Generates an in-depth personal diagnostic letter for a completed Mock / Diagnostic Exam.
  static ExamDiagnosisReport forExam({
    required AppState state,
    required ExamResult result,
    ExamSession? session,
  }) {
    final taxonomy = state.content.taxonomy;
    final passMarks = state.progress.passMarks(track: state.trackId);
    final trackLabel = state.currentTrack.label;
    final passedAll = result.passesGates(passMarks);

    final passedCats = <String>[];
    final failedCats = <(String cat, int pct, int needPct, int gapPct)>[];
    final borderlineCats = <(String cat, int pct, int marginPct)>[];

    for (final cat in Brand.categoryOrder) {
      final entry = result.byCategory[cat];
      if (entry == null || entry.$2 == 0) continue;
      final ratio = entry.$1 / entry.$2;
      final need = passMarks[cat] ?? 0.60;
      final pct = (ratio * 100).round();
      final needPct = (need * 100).round();
      if (ratio >= need) {
        passedCats.add(cat);
        if (pct - needPct <= 8) {
          borderlineCats.add((cat, pct, pct - needPct));
        }
      } else {
        failedCats.add((cat, pct, needPct, needPct - pct));
      }
    }
    failedCats.sort((a, b) => a.$4.compareTo(b.$4)); // closest gap first

    String catName(String c) => taxonomy.categories[c] ?? c;

    // Trend vs prior exams (if any)
    String trendSentence = '';
    final priorMocks = [
      for (final r in state.results)
        if (r.id != result.id && r.total >= 10) r,
    ];
    if (priorMocks.isNotEmpty && result.total >= 10) {
      final prevAvg = priorMocks.map((e) => e.percent).reduce((a, b) => a + b) / priorMocks.length;
      final delta = (result.percent - prevAvg).round();
      if (delta >= 5) {
        trendSentence =
            ' ที่น่ายินดีคือคะแนนรอบนี้พุ่งสูงกว่าค่าเฉลี่ยครั้งก่อนหน้าถึง +$delta% สะท้อนว่าการทบทวนช่วงที่ผ่านมาเริ่มออกดอกออกผลชัดเจน';
      } else if (delta <= -5) {
        trendSentence =
            ' เมื่อเทียบกับค่าเฉลี่ยเดิม (${prevAvg.round()}%) รอบนี้คะแนนลดลงเล็กน้อย $delta% ซึ่งมักเกิดจากชุดข้อสอบที่มีบทคำนวณหรือความล้าจากการจับเวลา อย่าเพิ่งเสียกำลังใจครับ';
      } else {
        trendSentence =
            ' ระดับคะแนนรอบนี้ทรงตัวใกล้เคียงค่าเฉลี่ยเดิม (${prevAvg.round()}%) กำลังอยู่ในช่วงสะสมความเสถียร';
      }
    }

    // Chapter 1: Gate & Readiness Verdict
    final ch1Paragraphs = <String>[];
    final String executiveSummary;
    final String verdictLabel;
    final Tone verdictTone;

    if (passedAll) {
      verdictLabel = 'ผ่านครบทั้ง 3 ด่าน';
      verdictTone = Tone.pass;
      executiveSummary =
          'คุณทำคะแนนรวม ${result.correct}/${result.total} ข้อ (${result.percent}%) ผ่านเกณฑ์ครบทุกวิชาตามระดับ$trackLabel แล้ว จุดโฟกัสจากนี้คือการสร้างระยะปลอดภัยเผื่อความตื่นเต้นในวันสอบจริง';
      ch1Paragraphs.add(
        'ขอแสดงความยินดีด้วยครับ ในการสอบ "${result.title}" ชุดนี้ คุณสามารถพาตัวเองข้ามเกณฑ์ขั้นต่ำของระดับ$trackLabel ได้ครบทุกหมวดวิชาที่เข้าสอบ รวมคะแนนได้ ${result.correct} จาก ${result.total} ข้อ (${result.percent}%)$trendSentence การผ่านครบทุกด่านแสดงว่าคุณไม่มีจุดบอดระดับวิกฤตที่ทำให้ตกยกชุดแล้ว',
      );
      if (borderlineCats.isNotEmpty) {
        final tightList = borderlineCats.map((b) => '${catName(b.$1)} (${b.$2}%, เหนือเกณฑ์ +${b.$3}%)').join(' และ ');
        ch1Paragraphs.add(
          'อย่างไรก็ตาม ในฐานะโค้ชผมยังอยากเตือนเรื่อง "ระยะปลอดภัย (Safety Margin)" สักนิดครับ เพราะในหมวด $tightList คะแนนของคุณยังอยู่เหนือเส้นผ่านแค่หลักหน่วย เปอร์เซ็นต์ระดับนี้อาจแกว่งได้เวลาเจอข้อสอบจริงที่กดดันหรือออกนอกแนว แนะนำให้ดันหมวดนี้ขึ้นไปอีกประมาณ +10% เพื่อให้ผ่านแบบอุ่นใจเต็มร้อยครับ',
        );
      } else {
        ch1Paragraphs.add(
          'ที่น่าชื่นชมยิ่งกว่านั้นคือทุกวิชามีระยะห่างจากเกณฑ์ขั้นต่ำค่อนข้างปลอดภัย หากรักษาความสม่ำเสมอแบบนี้ไปจนถึงวันสอบจริง อีก ${state.targetDays} วันข้างหน้าคุณมีโอกาสสอบผ่านภาค ก. ในรอบเดียวสูงมากครับ',
        );
      }
    } else if (failedCats.length == 1 && passedCats.isNotEmpty) {
      final blocker = failedCats.first;
      verdictLabel = 'ขาดอีก 1 ด่าน';
      verdictTone = Tone.flag;
      executiveSummary =
          'เข้าใกล้เส้นชัยมากแล้ว! ผ่านแล้ว ${passedCats.map(catName).join(' และ ')} เหลือเพียงวิชา ${catName(blocker.$1)} ที่ขาดอีก +${blocker.$4}% จะครบเกณฑ์$trackLabel';
      ch1Paragraphs.add(
        'ภาพรวมของการสอบรอบนี้ถือว่าน่าพอใจมากครับ คุณได้คะแนนรวม ${result.correct}/${result.total} ข้อ (${result.percent}%)$trendSentence โดยสามารถสอบผ่านเกณฑ์ในวิชา ${passedCats.map(catName).join(' และ ')} เรียบร้อยแล้ว ซึ่งยืนยันได้ว่าพื้นฐานส่วนใหญ่ของคุณพร้อมสำหรับการสอบระดับ$trackLabel แล้วครับ',
      );
      ch1Paragraphs.add(
        'ตอนนี้สิ่งเดียวที่กั้นระหว่างคุณกับใบผ่าน ก.พ. คือวิชา "${catName(blocker.$1)}" เพียงด่านเดียวเท่านั้น โดยรอบนี้คุณได้ ${blocker.$2}% จากเกณฑ์ ${blocker.$3}% (ขาดอีกเพียง ${blocker.$4}%) เนื่องจาก ก.พ. ใช้กติกาแบบ "ต้องผ่านทุกหมวด" แผนที่คุ้มที่สุดจากวันนี้คือไม่ต้องเสียเวลากับวิชาที่ผ่านนิ่งแล้ว แต่ให้เทน้ำหนักการซ้อม 70% มาปั้นวิชา ${catName(blocker.$1)} เพิ่มอีกเพียงไม่กี่ข้อก็จะปลดล็อกผ่านครบทั้ง 3 ด่านทันทีครับ',
      );
    } else {
      verdictLabel = 'ยังไม่ผ่านเกณฑ์';
      verdictTone = Tone.miss;
      final missText = failedCats.map((f) => '${catName(f.$1)} (ได้ ${f.$2}% / เกณฑ์ ${f.$3}%)').join(', ');
      executiveSummary =
          'คะแนนรวม ${result.percent}% ($missText) — ระบบสแกนพบช่องว่างสำคัญที่แก้ได้ทันทีด้วยแผนซ่อมเฉพาะจุดภายใน ${state.targetDays} วันที่เหลือ';
      ch1Paragraphs.add(
        'รอบนี้ทำคะแนนรวมได้ ${result.correct}/${result.total} ข้อ (${result.percent}%)$trendSentence โดยยังมีวิชาที่คะแนนยังไม่แตะเส้นขั้นต่ำของระดับ$trackLabel ได้แก่ $missText แม้ผลสอบชุดนี้จะยังไม่ผ่านเกณฑ์ แต่ข่าวดีที่สุดคือคุณได้ "แผนที่จุดอ่อน" ที่แม่นยำมาอยู่ในมือแล้วตั้งแต่ตอนนี้ครับ',
      );
      ch1Paragraphs.add(
        'ผู้สอบจำนวนมากมักเสียเวลาอ่านซ้ำทุกเรื่องแบบหว่านแห แต่จากสถิติชุดนี้เราไม่ต้องเดาเลยครับว่าควรเริ่มอุดรูรั่วตรงไหนก่อน หากเราหยิบเฉพาะจุดที่น้ำหนักข้อสอบสูงและยังได้คะแนนต่ำใน $missText มาซ่อมทีละเรื่อง ภายใน ${state.targetDays} วันที่เหลือคะแนนจะขยับขึ้นได้เร็วกว่าการอ่านทั่วไปหลายเท่าครับ',
      );
    }

    // Chapter 2: Pacing, Unanswered, Time-Trap & Confidence Psychology
    final pacingParagraphs = <String>[];
    final elapsedSecs = result.elapsed.inSeconds;
    final avgSecPerAttempt = result.answered > 0 ? (elapsedSecs / result.answered).round() : 0;
    final unanswered = result.total - result.answered;
    final attemptPattern = result.pattern(passMarks['A1'] ?? 0.60);
    final slowCount = result.slow ?? 0;

    if (attemptPattern == AttemptPattern.outOfTime || unanswered > 0) {
      pacingParagraphs.add(
        'ในแง่การบริหารเวลา รอบนี้มีสัญญาณเตือนเรื่องความเร็วครับ เพราะยังเหลือข้อที่ไม่ได้ส่งคำตอบอยู่ถึง $unanswered ข้อ ${unanswered >= 3 ? "(ใช้เวลาชิดเพดานเวลาสอบ)" : ""} ในห้องสอบ ก.พ. จริง การปล่อยกระดาษว่างเท่ากับเสียสิทธิ์ลุ้นคะแนนไปดื้อๆ แม้ไม่ชัวร์ก็ควรตัดตัวเลือกที่ผิดออกแล้วเลือกข้อที่มีโอกาสที่สุดก่อนหมดเวลา',
      );
      pacingParagraphs.add(
        'เทคนิคแก้ที่เห็นผลทันทีคือ "กฎ 90 วินาที": หากอ่านโจทย์หรือคำนวณข้อไหนเกิน 90 วินาทียังไม่เห็นทางออก ให้กดปักธงข้ามไปเก็บข้อกฎหมายหรือภาษาไทยที่ทำเร็วกว่าทันที แล้วค่อยวนกลับมาเก็บข้อปักธงช่วงท้าย จะช่วยไม่ให้ความลนลานทำคะแนนช่วงหลังพังทั้งชุดครับ',
      );
    } else if (attemptPattern == AttemptPattern.rushed) {
      final limitMins = result.limit?.inMinutes ?? 55;
      final usedMins = (elapsedSecs / 60).round().clamp(1, limitMins);
      pacingParagraphs.add(
        'จุดสังเกตสำคัญรอบนี้คือ "สปีดเร็วกว่าปกติแต่ความแม่นยังตามไม่ทัน" ครับ คุณใช้เวลาทำข้อสอบเพียงประมาณ $usedMins นาที จากเวลาที่มี $limitMins นาที (เฉลี่ยข้อละ ~$avgSecPerAttempt วินาที ซึ่งเร็วกว่าเวลาเฉลี่ยสนามจริงที่ $avgSecPerAttempt vs $_ocscRealSecondsPerQuestion วินาทีมาก) แต่ผลลัพธ์กลับเสียคะแนนในข้อที่ไม่น่าพลาด',
      );
      pacingParagraphs.add(
        'อาการแบบนี้มักเกิดจากการกวาดสายตาเร็วเกินไปจนมองข้ามคำพลิกความหมายอย่าง "ไม่ถูกต้อง", "ยกเว้น", หรือตัวเลขฐานเปรียบเทียบ ลองปรับจังหวะให้อ่านช้าลงสัก 10–15 วินาทีต่อข้อ พร้อมกดขีดฆ่าตัวเลือกที่มั่นใจว่าผิดทิ้งทีละข้อ จะช่วยดึงความแม่นกลับมาได้ทันทีโดยที่เวลายังเหลือเฟือครับ',
      );
    } else {
      final paceEval = avgSecPerAttempt == 0
          ? 'ยังไม่มีข้อมูลเวลาต่อข้อครบถ้วน'
          : avgSecPerAttempt <= _ocscRealSecondsPerQuestion
              ? 'เฉลี่ยประมาณ $avgSecPerAttempt วินาที/ข้อ ซึ่งทันต่อเกณฑ์จริงของสำนักงาน ก.พ. (เฉลี่ย ~$_ocscRealSecondsPerQuestion วินาที/ข้อ)'
              : 'เฉลี่ยประมาณ $avgSecPerAttempt วินาที/ข้อ ซึ่งเริ่มช้ากว่าจังหวะสนามจริงเล็กน้อย (เกณฑ์มาตรฐาน ~$_ocscRealSecondsPerQuestion วินาที/ข้อ)';
      pacingParagraphs.add(
        'ด้านการบริหารเวลา รอบนี้คุณทำครบทั้ง ${result.answered}/${result.total} ข้อ และใช้จังหวะค่อนข้างสม่ำเสมอ ($paceEval) ${slowCount > 0 ? "อย่างไรก็ตาม ยังแอบมีข้อที่ใช้เวลาคิดนานผิดปกติอยู่ $slowCount ข้อ ซึ่งเป็นจุดดูดเวลาแฝงที่ควรฝึกสูตรลัดเพิ่มเติม" : "ถือว่าคุมสติและความต่อเนื่องตลอดทั้งฉบับได้ดีมากครับ"}',
      );
    }

    final fluency = state.fluencyReport;
    final cal = state.calibrationReport;
    if (cal.tendency == CalibrationTendency.overconfident || state.progress.confidentMisses().isNotEmpty) {
      final cm = state.progress.confidentMisses().length;
      pacingParagraphs.add(
        'เมื่อผสานข้อมูลจากประวัติการฝึกด้วยระบบ Calibration พบว่าคุณมีกลุ่มข้อ "มั่นใจแต่พลาด (Hypercorrection)" สะสมอยู่ $cm ข้อ ข้อกลุ่มนี้คือจุดอันตรายในวันสอบจริงเพราะสมองจำหลักที่คลาดเคลื่อนไว้แบบฝังแน่น การเปิดทบทวนด้วย Flashcard วันละ 5 นาทีจะช่วยล้างความจำผิดจุดนี้ได้ดีที่สุดครับ',
      );
    } else if (cal.tendency == CalibrationTendency.underconfident) {
      pacingParagraphs.add(
        'อีกมุมหนึ่งที่สถิติยืนยันได้ดีคือ คุณมักทำคะแนนได้สูงกว่าความมั่นใจที่ประเมินตัวเองไว้ (Underconfident) ซึ่งแปลว่าความรู้จริงแน่นกว่าที่รู้สึก ขอให้เชื่อสัญชาตญาณและหลักการรอบแรกของตัวเองมากขึ้น อย่าลังเลเปลี่ยนคำตอบโดยไม่มีเหตุผลใหม่ในห้องสอบครับ',
      );
    } else if (fluency.timeTrapCount >= 2) {
      pacingParagraphs.add(
        'ข้อมูลสะสมยังตรวจพบข้อ Time-Trap (ตอบถูกแต่ใช้เวลานานเกิน 90 วินาที) อยู่ ${fluency.timeTrapCount} ข้อ หากฝึกซ้ำข้อกลุ่มนี้ในโหมดสปีดให้คุ้นมือ จะช่วยประหยัดเวลาในสนามจริงไปได้อีกหลายนาทีเลยครับ',
      );
    }

    // Chapter 3: Deep Dive into Wrong Items / Clusters / Patterns / Misconceptions
    final deepParagraphs = <String>[];
    String? deepCallout;
    DiagnosisAction? deepAction;

    final wrongItems = session == null
        ? <Item>[]
        : [
            for (final i in session.scored)
              if (!i.credits(session.answers[i.id])) i,
          ];

    if (wrongItems.isNotEmpty && session != null) {
      // Find wrong cluster with highest impact (wrong count * exam weight)
      final wrongByCluster = <String, int>{};
      final totalByCluster = <String, int>{};
      final patternCounts = <String, int>{};
      final misCounts = <String, int>{};

      for (final item in session.scored) {
        final cid = item.cluster ?? item.category;
        totalByCluster[cid] = (totalByCluster[cid] ?? 0) + 1;
        final picked = session.answers[item.id];
        if (!item.credits(picked)) {
          wrongByCluster[cid] = (wrongByCluster[cid] ?? 0) + 1;
          final patId = picked != null ? (item.patterns[picked] ?? item.patterns.values.firstOrNull) : item.patterns.values.firstOrNull;
          if (patId != null) patternCounts[patId] = (patternCounts[patId] ?? 0) + 1;
          final misId = picked != null ? (item.misconceptions[picked] ?? item.misconceptions.values.firstOrNull) : item.misconceptions.values.firstOrNull;
          if (misId != null) misCounts[misId] = (misCounts[misId] ?? 0) + 1;
        }
      }

      String? topWeakCluster;
      double bestImpact = -1;
      for (final e in wrongByCluster.entries) {
        final w = taxonomy.clusters[e.key]?.examWeight ?? 0.05;
        final score = e.value * (1.0 + w * 10);
        if (score > bestImpact) {
          bestImpact = score;
          topWeakCluster = e.key;
        }
      }

      if (topWeakCluster != null) {
        final cl = taxonomy.clusters[topWeakCluster];
        final clLabel = cl?.label ?? catName(topWeakCluster);
        final wrongCount = wrongByCluster[topWeakCluster] ?? 0;
        final totalCount = totalByCluster[topWeakCluster] ?? wrongCount;
        final weightPct = ((cl?.examWeight ?? 0.05) * 100).round();
        final isRealCluster = cl != null;

        deepParagraphs.add(
          'เมื่อเจาะลงไปในกระดาษคำตอบรายข้อ พบว่าเรื่องที่ดึงคะแนนรอบนี้ลงมากที่สุดและคุ้มค่าแก่การซ่อมด่วนที่สุดคือ "$clLabel" ซึ่งคุณพลาดไป $wrongCount จาก $totalCount ข้อ เรื่องนี้มีน้ำหนักออกสอบจริงใน ก.พ. สูงถึงประมาณ $weightPct% ของข้อสอบทั้งหมด การเก็บเรื่องนี้ให้แม่นขึ้นเพียงบทเดียวจึงส่งผลบวกต่อคะแนนรวมเร็วกว่าบทอื่นชัดเจน',
        );
        deepAction = DiagnosisAction(
          label: 'เจาะซ่อมบท "$clLabel" ทันที (${state.drillCountLimit} ข้อ)',
          kind: isRealCluster ? DiagnosisActionKind.drillCluster : DiagnosisActionKind.drillCategory,
          category: isRealCluster ? cl.family : topWeakCluster,
          clusterId: isRealCluster ? cl.id : null,
        );
      }

      if (patternCounts.isNotEmpty) {
        final sortedPats = patternCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final topPat = taxonomy.patterns[sortedPats.first.key];
        if (topPat != null) {
          deepParagraphs.add(
            'นอกจากนี้ อัลกอริทึมยังตรวจพบ "แพทเทิร์นกับดัก" ที่ซ้ำกันในข้อที่คุณตอบผิดถึง ${sortedPats.first.value} ข้อ คืออาการ "${topPat.label}" — ซึ่งมักเกิดจากพฤติกรรม: ${topPat.description}',
          );
          deepCallout = 'ทริคแก้จุดพลาด "${topPat.label}": ${topPat.studyTip}';
        }
      }

      if (misCounts.isNotEmpty) {
        final sortedMis = misCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        final topMis = taxonomy.misconceptions[sortedMis.first.key];
        if (topMis != null) {
          deepParagraphs.add(
            'ในเชิงเนื้อหา พบความเข้าใจที่คลาดเคลื่อนเฉพาะจุดในเรื่อง "${topMis.title}" (หลายคนมักเข้าใจว่า ${topMis.belief} แต่หลักที่ถูกต้องคือ ${topMis.correctRule}) หากจำหลักนี้ให้แม่นคุณจะได้คะแนนส่วนนี้คืนมาแบบไม่ถูกหลอกซ้ำอีกครับ',
          );
          deepCallout ??= 'หลักจำที่ถูกต้อง: ${topMis.fix}';
        }
      }
    }

    if (deepParagraphs.isEmpty) {
      final focusList = state.progress.focus(n: 2);
      if (focusList.isNotEmpty) {
        final f = focusList.first;
        deepParagraphs.add(
          'จากสถิติ Bayesian ที่ประเมินร่วมกับน้ำหนักข้อสอบจริง จุดคานงัดอันดับ 1 ที่ควรโฟกัสในขั้นต่อไปคือ "${f.cluster.label}" (ปัจจุบันประเมินความแม่นยำที่ ${(f.mean * 100).round()}% และมีน้ำหนักออกสอบจริง ${(f.cluster.examWeight * 100).round()}%) การฝึกซ่อมบทนี้ให้เกิน 80% จะเป็นกันชนชั้นดีในวันสอบจริงครับ',
        );
        deepAction = DiagnosisAction(
          label: 'ฝึกบท "${f.cluster.label}" (${state.drillCountLimit} ข้อ)',
          kind: DiagnosisActionKind.drillCluster,
          category: f.cluster.family,
          clusterId: f.cluster.id,
        );
      } else {
        deepParagraphs.add(
          'รอบนี้ยังไม่มีข้อที่พลาดให้ต้องกังวลเลยครับ รักษาความสม่ำเสมอโดยสุ่มฝึกคละ 3 หมวดสัปดาห์ละ 2–3 รอบเพื่อให้สมองคุ้นกับรูปแบบโจทย์และตัวบทกฎหมายที่ออกสอบบ่อยครับ',
        );
      }
    }

    // Chapter 4: Action Plan for remaining days
    final planParagraphs = _buildActionPlanParagraphs(
      state: state,
      wrongCount: wrongItems.length,
      failedSubjectNames: failedCats.map((f) => catName(f.$1)).toList(),
      hasTimeTrap: slowCount > 0 || fluency.timeTrapCount > 0,
      hasPatternAlert: state.progress.patternAlerts().isNotEmpty,
    );

    final DiagnosisAction planAction;
    if (wrongItems.isNotEmpty) {
      planAction = DiagnosisAction(
        label: 'เริ่มขั้นที่ 1: ลุยซ่อมข้อผิดจากชุดนี้ (${wrongItems.length} ข้อ)',
        kind: DiagnosisActionKind.retryWrongItems,
        customItems: wrongItems,
      );
    } else if (fluency.slowCorrectItemIds.isNotEmpty) {
      planAction = const DiagnosisAction(
        label: 'ฝึกสปีดลด Time-Trap',
        kind: DiagnosisActionKind.fluencyDrill,
      );
    } else {
      planAction = DiagnosisAction(
        label: 'ตะลุยฝึกคละ 3 หมวด (${state.drillCountLimit} ข้อ)',
        kind: DiagnosisActionKind.configuredDrill,
      );
    }

    return ExamDiagnosisReport(
      reportTitle: 'คำวินิจฉัยผลสอบ • ${result.title}',
      subtitle: 'วิเคราะห์จากกระดาษคำตอบ + สถิติ Bayesian + เกณฑ์$trackLabel',
      verdictLabel: verdictLabel,
      verdictTone: verdictTone,
      executiveSummary: executiveSummary,
      statsChips: [
        ('คะแนนรวม', '${result.correct}/${result.total} (${result.percent}%)'),
        ('เฉลี่ย/ข้อ', avgSecPerAttempt > 0 ? '$avgSecPerAttempt วิ' : '-'),
        ('ข้อผิดรอบนี้', '${wrongItems.length} ข้อ'),
      ],
      chapters: [
        DiagnosisChapter(
          badge: '1. ประเมินเกณฑ์ผ่าน ก.พ.',
          headline: passedAll
              ? 'ภาพรวมผ่านครบทุกด่านแล้ว เหลือเก็บระยะปลอดภัย'
              : failedCats.length == 1
                  ? 'ขาดอีกเพียงด่านเดียวก็จะผ่านครบ 3 วิชา'
                  : 'แผนที่จุดบอดชัดแล้ว เริ่มอุดทีละด่านได้ทันที',
          paragraphs: ch1Paragraphs,
          tone: verdictTone,
          icon: passedAll ? Icons.verified_rounded : Icons.analytics_rounded,
          action: failedCats.isNotEmpty
              ? DiagnosisAction(
                  label: 'ซ่อมวิชาที่ขาด: ${catName(failedCats.first.$1)} (${state.drillCountLimit} ข้อ)',
                  kind: DiagnosisActionKind.drillCategory,
                  category: failedCats.first.$1,
                )
              : null,
        ),
        DiagnosisChapter(
          badge: '2. สปีดและความมั่นใจ',
          headline: 'วิเคราะห์จังหวะการทำข้อสอบและอาการลน/สะเพร่า',
          paragraphs: pacingParagraphs,
          tone: attemptPattern == AttemptPattern.outOfTime || attemptPattern == AttemptPattern.rushed
              ? Tone.flag
              : Tone.action,
          icon: Icons.speed_rounded,
          action: slowCount > 0 || fluency.timeTrapCount > 0
              ? const DiagnosisAction(
                  label: 'ฝึกทำข้อ Time-Trap ให้ไวขึ้น',
                  kind: DiagnosisActionKind.fluencyDrill,
                )
              : state.progress.confidentMisses().isNotEmpty
                  ? const DiagnosisAction(
                      label: 'เปิดแฟลชการ์ดล้างความจำผิด',
                      kind: DiagnosisActionKind.flashcards,
                    )
                  : null,
        ),
        DiagnosisChapter(
          badge: '3. จุดคานงัด & กับดักข้อสอบ',
          headline: 'เรื่องที่ดึงคะแนนลงมากที่สุดและวิธีแก้ตรงจุด',
          paragraphs: deepParagraphs,
          callout: deepCallout,
          tone: deepCallout != null ? Tone.miss : Tone.action,
          icon: Icons.gps_fixed_rounded,
          action: deepAction,
        ),
        DiagnosisChapter(
          badge: '4. แผนซ่อมส่วนตัว',
          headline: '3 ขั้นตอนลงมือพัฒนาต่อภายใน ${state.targetDays} วันที่เหลือ',
          paragraphs: planParagraphs,
          tone: Tone.pass,
          icon: Icons.route_rounded,
          action: planAction,
        ),
      ],
    );
  }

  /// Generates a holistic longitudinal narrative diagnosis across all study history
  /// (used from the Progress Tab Bayesian Diagnosis card).
  static ExamDiagnosisReport forOverall({required AppState state}) {
    final progress = state.progress;
    final taxonomy = state.content.taxonomy;
    final passMarks = progress.passMarks(track: state.trackId);
    final byCat = progress.byCategory();
    final seals = progress.seals(track: state.trackId, minAnswered: 5);
    final range = progress.readinessRange(minAnswered: 5);
    final trackLabel = state.currentTrack.label;
    final totalDone = state.attempts.length;

    String catName(String c) => taxonomy.categories[c] ?? c;

    if (totalDone < 5) {
      return ExamDiagnosisReport(
        reportTitle: 'รายงานคำวินิจฉัยภาพรวมผู้สอบ',
        subtitle: 'ประมวลผลจาก Bayesian Readiness Model • เกณฑ์$trackLabel',
        verdictLabel: 'กำลังเก็บข้อมูลตั้งต้น',
        verdictTone: Tone.neutral,
        executiveSummary:
            'ตอนนี้คุณทำข้อสอบไปแล้ว $totalDone ข้อ ยังขาดอีก ${(5 - totalDone).clamp(1, 5)} ข้อเพื่อให้ระบบคำนวณช่วงความเชื่อมั่นและสแกนแพทเทิร์นจุดอ่อนได้อย่างแม่นยำครับ',
        statsChips: [
          ('ทำแล้วทั้งหมด', '$totalDone ข้อ'),
          ('เป้าหมายสายงาน', state.dreamRole),
          ('เหลือเวลา', '${state.targetDays} วัน'),
        ],
        chapters: [
          DiagnosisChapter(
            badge: 'ขั้นเริ่มต้น',
            headline: 'วางฐานข้อมูลให้แม่นก่อนเริ่มตะลุย',
            paragraphs: [
              'ระบบ Bayesian ของ Baigorpor ออกแบบมาเพื่อไม่ต้องให้คุณอ่านทุกบทเท่าๆ กัน แต่จะคำนวณความแม่นยำรายหัวข้อเทียบกับน้ำหนักข้อสอบจริง ก.พ. แล้วจัดลำดับจุดอ่อนที่มีผลต่อคะแนนสูงสุดมาให้ซ่อมก่อนครับ',
              'แนะนำให้เริ่มทำโหมดฝึกสัก ${state.drillCountLimit} ข้อ หรือทดสอบ Mini Mock สัก 1 ชุด เพื่อให้ระบบเห็นจุดแข็ง-จุดอ่อนครบทั้ง 3 วิชา (คิดวิเคราะห์, ภาษาอังกฤษ, กฎหมาย ก.พ.) แล้วกลับมาเปิดคำวินิจฉัยนี้ซ้ำ คุณจะเห็นคำแนะนำรายบุคคลแบบละเอียดทันทีครับ',
            ],
            tone: Tone.action,
            icon: Icons.explore_rounded,
            action: DiagnosisAction(
              label: 'เริ่มฝึกเก็บข้อมูลตอนนี้ (${state.drillCountLimit} ข้อ)',
              kind: DiagnosisActionKind.configuredDrill,
            ),
          ),
        ],
      );
    }

    final readinessPct = range == null ? ((progress.readiness(minAnswered: 5) ?? 0.6) * 100).round() : (range.$2 * 100).round();
    final lowPct = range == null ? readinessPct : (range.$1 * 100).round();
    final highPct = range == null ? readinessPct : (range.$3 * 100).round();

    final clearedCount = seals.values.where((s) => s == SealState.cleared).length;
    final weakCats = <String>[];
    final closeCats = <String>[];
    for (final cat in Brand.categoryOrder) {
      final ratio = byCat[cat] ?? 0.6;
      final need = passMarks[cat] ?? 0.6;
      if (ratio >= need) continue;
      if (ratio >= need - 0.07) {
        closeCats.add('${catName(cat)} (${(ratio * 100).round()}% / เกณฑ์ ${(need * 100).round()}%)');
      } else {
        weakCats.add('${catName(cat)} (${(ratio * 100).round()}% / เกณฑ์ ${(need * 100).round()}%)');
      }
    }

    final (preAcc, recentAcc) = state.masteryGain();
    String trajectoryText = '';
    if (preAcc != null && recentAcc != null) {
      final diff = ((recentAcc - preAcc) * 100).round();
      if (diff >= 5) {
        trajectoryText =
            ' ที่น่าประทับใจคือเมื่อเทียบผลงานช่วงแรก (${(preAcc * 100).round()}%) กับช่วงล่าสุด (${(recentAcc * 100).round()}%) ความแม่นยำของคุณไต่ระดับขึ้นถึง +$diff% ยืนยันว่าวิธีการทบทวนของคุณกำลังมาถูกทางแล้วครับ';
      } else if (diff <= -5) {
        trajectoryText =
            ' ช่วงหลังคะแนนเฉลี่ยลดจาก ${(preAcc * 100).round()}% มาอยู่ที่ ${(recentAcc * 100).round()}% ซึ่งอาจเป็นเพราะเริ่มเข้าทำหมวดที่ยากขึ้นหรือเร่งสปีดเกินไป ลองสลับกลับมาเก็บข้อที่พลาดให้เข้าที่ก่อนครับ';
      } else {
        trajectoryText =
            ' พัฒนาการล่าสุดอยู่ที่ ${(recentAcc * 100).round()}% ใกล้เคียงกับฐานเดิม (${(preAcc * 100).round()}%) ถึงเวลาดันเพดานคะแนนขึ้นจากจุดอ่อนรายบทแล้วครับ';
      }
    }

    final ch1Paragraphs = <String>[
      'เมื่อประมวลผลจากประวัติการทำข้อสอบทั้งหมด $totalDone ข้อด้วยโมเดล Bayesian พร้อมถ่วงน้ำหนักข้อสอบจริงและความสดใหม่ของความจำ ระบบประเมิน "ความพร้อมสอบภาค ก." ระดับ$trackLabel ของคุณอยู่ที่ประมาณ $readinessPct% (ช่วงความเชื่อมั่น $lowPct% – $highPct%)$trajectoryText',
      if (weakCats.isEmpty && closeCats.isEmpty)
        'ตอนนี้ค่าประเมินของทั้ง 3 หมวดวิชาอยู่ในโซนผ่านเกณฑ์แล้ว ($clearedCount/3 ด่าน) เป้าหมายหลักของคุณไม่ใช่การเรียนพื้นฐานใหม่ แต่เป็นการทำ Mock Exam จับเวลาเต็มรูปแบบ 100 ข้อ เพื่อฝึกความอึดและรักษาสปีดให้คงเส้นคงวาตลอด 3 ชั่วโมงครับ'
      else
        'หากแยกดูเป็นรายด่าน พบว่า ${weakCats.isNotEmpty ? "ด่านที่ยังต้องเร่งเติมฐานมากที่สุดคือ ${weakCats.join(', ')}" : ""} ${closeCats.isNotEmpty ? "${weakCats.isNotEmpty ? "และ" : ""}ด่านที่จ่อใกล้เส้นผ่านมากแล้วคือ ${closeCats.join(', ')}" : ""} ขอให้จำหลักสำคัญว่า ก.พ. ตัดสิทธิ์ถ้าตกแม้แต่วิชาเดียว จึงควรปลดล็อกด่านที่ต่ำกว่าเกณฑ์ก่อนเป็นอันดับแรกครับ',
    ];

    // Chapter 2: Statistically Significant Error Patterns + Metacognition Tags
    final alerts = progress.patternAlerts();
    final topHits = progress.patternHits();
    final tags = state.errorTagCounts;
    final patParagraphs = <String>[];
    String? patCallout;

    if (alerts.isNotEmpty) {
      final a = alerts.first;
      patParagraphs.add(
        'ระบบตรวจพบสัญญาณสถิติที่มีนัยสำคัญ (Z-score = ${a.z.toStringAsFixed(1)}) ว่าคุณติดกับดักแพทเทิร์น "${a.pattern.label}" บ่อยผิดปกติ (พลาดด้วยรูปแบบนี้ถึง ${a.observed} ครั้ง จากที่โอกาสสุ่มควรอยู่ราว ${a.expected.toStringAsFixed(1)} ครั้ง) สาเหตุหลักเกิดจาก: ${a.pattern.description}',
      );
      patCallout = 'วิธีปลดล็อก "${a.pattern.label}": ${a.pattern.studyTip}';
    } else if (topHits.isNotEmpty) {
      final top = topHits.first;
      patParagraphs.add(
        'จากข้อที่เคยทำผิดทั้งหมด แพทเทิร์นความพลาดที่พบบ่อยที่สุดของคุณคือ "${top.$1.label}" (${top.$2} ข้อ) — ลักษณะคือ ${top.$1.description} แม้ยังไม่ถึงขั้นวิกฤต แต่หากระวังจุดนี้เป็นพิเศษจะได้คะแนนเพิ่มกลับมาฟรีๆ อีกหลายข้อครับ',
      );
      patCallout = 'คำแนะนำ: ${top.$1.studyTip}';
    } else {
      patParagraphs.add(
        'ยังไม่พบแพทเทิร์นความผิดพลาดแบบซ้ำซากเฉพาะจุดครับ ความผิดพลาดที่เกิดขึ้นกระจายตัวตามปกติในแต่ละเรื่อง แสดงว่าคุณไม่ได้มีจุดบอดเชิงโครงสร้างที่น่ากังวล',
      );
    }

    if (tags.isNotEmpty) {
      final sortedTags = tags.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      final topTag = sortedTags.first;
      final tagAdvice = switch (topTag.key) {
        'careless' =>
          'สาเหตุที่คุณระบุตัวเองบ่อยที่สุด (${topTag.value} ครั้ง) คือ "อ่านโจทย์พลาด" — นี่เป็นคะแนนที่เสียดายที่สุดเพราะคุณมีความรู้อยู่แล้ว แนะนำให้หยุดอ่านทวนคีย์เวิร์ดท้ายคำถามก่อนกดเลือกคำตอบทุกครั้ง 3 วินาทีครับ',
        'concept' =>
          'สาเหตุหลักที่บันทึกไว้บ่อยสุด (${topTag.value} ครั้ง) คือ "สับสนหลักหรือข้อยกเว้น" — แนะนำให้เปิดแฟลชการ์ดวันละ 10 ใบเพื่อแยกคู่หลักเกณฑ์ที่คล้ายกันให้เด็ดขาดก่อนลงสนามครับ',
        'execution' =>
          'จุดที่คุณสะดุดบ่อย (${topTag.value} ครั้ง) คือ "คำนวณหรือแปลศัพท์พลาด" — ควรใช้กระดาษทดระหว่างทำข้อสอบจริงจังขึ้นและทวนสูตร/คำศัพท์รากศัพท์ที่ใช้บ่อยใน ก.พ. ครับ',
        _ =>
          'คุณกดบันทึก "เดา" ไว้ ${topTag.value} ครั้ง สะท้อนว่ามีบางหมวดที่ยังไม่คุ้นเนื้อหา ควรกลับไปฝึกโหมดเจาะรายหัวข้อทีละเรื่องเพื่อเปลี่ยนจากเดาเป็นความรู้จริงครับ',
      };
      patParagraphs.add(tagAdvice);
    }

    // Chapter 3: Priority Clusters (Focus) + Calibration & Fluency
    final focus = progress.focus(n: 3);
    final focusParagraphs = <String>[];
    DiagnosisAction? focusAction;

    if (focus.isNotEmpty) {
      final first = focus.first;
      final others = focus.skip(1).map((e) => '"${e.cluster.label}" (${(e.mean * 100).round()}%)').join(' และ ');
      focusParagraphs.add(
        'เมื่อจัดลำดับความคุ้มค่าจาก (ช่องว่างความแม่น × น้ำหนักออกสอบ ก.พ.) บทที่อัลกอริทึมแนะนำให้หยิบมาซ่อมเป็นอันดับ 1 คือ "${first.cluster.label}" (ปัจจุบันประเมินที่ ${(first.mean * 100).round()}%, น้ำหนักข้อสอบจริง ${(first.cluster.examWeight * 100).round()}%) ${others.isNotEmpty ? "รองลงมาคือ $others" : ""}',
      );
      focusAction = DiagnosisAction(
        label: 'เริ่มซ่อม "${first.cluster.label}" (${state.drillCountLimit} ข้อ)',
        kind: DiagnosisActionKind.drillCluster,
        category: first.cluster.family,
        clusterId: first.cluster.id,
      );
    }

    final cal = state.calibrationReport;
    final fluency = state.fluencyReport;
    focusParagraphs.add(
      'นอกจากนี้ ${cal.brierScore == null ? "หากฝึกโหมด Drill พร้อมกดระดับความมั่นใจบ่อยขึ้น ระบบจะวัดความแม่นของการประเมินตัวเอง (Calibration) ให้ได้ละเอียดขึ้น" : "ดัชนีประเมินตัวเองของคุณอยู่ในกลุ่ม ${cal.tendency.label} (Brier Score ${cal.brierScore!.toStringAsFixed(2)})"} และด้านความเร็วทำข้อสอบเฉลี่ยอยู่ที่ ${fluency.timedCount > 0 ? "${fluency.averageSeconds} วินาที/ข้อ (พบ Time-Trap >90 วิ จำนวน ${fluency.timeTrapCount} ข้อ)" : "รอข้อมูลจับเวลาเพิ่มเติม"}',
    );

    final mistakesCount = progress.mistakes().length;
    final planParagraphs = _buildActionPlanParagraphs(
      state: state,
      wrongCount: mistakesCount,
      failedSubjectNames: [
        for (final cat in Brand.categoryOrder)
          if ((byCat[cat] ?? 0.6) < (passMarks[cat] ?? 0.6)) catName(cat),
      ],
      hasTimeTrap: fluency.timeTrapCount > 0,
      hasPatternAlert: alerts.isNotEmpty,
    );

    final verdictTone = (weakCats.isEmpty && closeCats.isEmpty)
        ? Tone.pass
        : weakCats.isEmpty
            ? Tone.flag
            : Tone.miss;

    return ExamDiagnosisReport(
      reportTitle: 'รายงานคำวินิจฉัยภาพรวมผู้สอบ',
      subtitle: 'วิเคราะห์เชิงลึกแบบองค์รวมสำหรับเป้าหมาย "${state.dreamRole}" ($trackLabel)',
      verdictLabel: verdictTone == Tone.pass
          ? 'ความพร้อมเกณฑ์ดี ($readinessPct%)'
          : verdictTone == Tone.flag
              ? 'ใกล้ครบเกณฑ์ ($readinessPct%)'
              : 'เร่งเสริมจุดอ่อน ($readinessPct%)',
      verdictTone: verdictTone,
      executiveSummary:
          'ความพร้อมคาดการณ์อยู่ที่ $readinessPct% (ช่วง $lowPct%–$highPct%) จากการฝึกสะสม $totalDone ข้อ และจำลองสอบ ${state.results.length} ครั้ง พร้อมแนวทางเก็บคะแนนแบบตรงจุด',
      statsChips: [
        ('ความพร้อม Bayesian', '$readinessPct%'),
        ('คลังข้อผิดค้างซ่อม', '$mistakesCount ข้อ'),
        ('Time-Trap >90 วิ', '${fluency.timeTrapCount} ข้อ'),
      ],
      chapters: [
        DiagnosisChapter(
          badge: '1. ภาพรวมความพร้อม ก.พ.',
          headline: 'ระดับความพร้อมและแนวโน้มพัฒนาการเทียบเกณฑ์$trackLabel',
          paragraphs: ch1Paragraphs,
          tone: verdictTone,
          icon: Icons.insights_rounded,
          action: weakCats.isEmpty && closeCats.isEmpty
              ? const DiagnosisAction(label: 'ทดสอบ Mini Mock 30 ข้อ', kind: DiagnosisActionKind.startMock)
              : null,
        ),
        DiagnosisChapter(
          badge: '2. นิสัยและแพทเทิร์นความพลาด',
          headline: 'ตัวแปรแอบแฝงที่ดึงคะแนนลงโดยไม่รู้ตัว',
          paragraphs: patParagraphs,
          callout: patCallout,
          tone: alerts.isNotEmpty ? Tone.miss : Tone.action,
          icon: Icons.psychology_alt_rounded,
          action: mistakesCount > 0
              ? const DiagnosisAction(label: 'เปิดคลังข้อผิดเพื่อล้างตา', kind: DiagnosisActionKind.mistakeReview)
              : null,
        ),
        DiagnosisChapter(
          badge: '3. ลำดับความคุ้มค่า & ความเร็ว',
          headline: 'บทเรียนที่ให้ผลตอบแทนคะแนนสูงสุดต่อชั่วโมงการอ่าน',
          paragraphs: focusParagraphs,
          tone: Tone.action,
          icon: Icons.gps_fixed_rounded,
          action: focusAction,
        ),
        DiagnosisChapter(
          badge: '4. แผนซ่อมส่วนตัว',
          headline: 'ก้าวถัดไปตลอด ${state.targetDays} วันก่อนวันสอบจริง',
          paragraphs: planParagraphs,
          tone: Tone.pass,
          icon: Icons.route_rounded,
          action: mistakesCount > 0
              ? DiagnosisAction(
                  label: 'ล้างตาข้อผิดทันที (${state.drillCountLimit} ข้อ)',
                  kind: DiagnosisActionKind.mistakeReview,
                )
              : DiagnosisAction(
                  label: 'ฝึกตามค่าที่ล็อกไว้ (${state.drillCountLimit} ข้อ)',
                  kind: DiagnosisActionKind.configuredDrill,
                ),
        ),
      ],
    );
  }

  /// Generates a mentor-grade narrative report for a completed Drill session.
  static ExamDiagnosisReport forDrill({
    required AppState state,
    required DrillSessionReport drill,
  }) {
    final weakest = drill.weakestTopic;
    final strongest = drill.strongestTopic;
    final taxonomy = state.content.taxonomy;

    final ch1 = <String>[
      'ในรอบตะลุยฝึก "${drill.scopeLabel}" ที่ตั้งเป้าไว้ ${drill.targetCount} ข้อ คุณทำสำเร็จไป ${drill.answeredCount} ข้อ ได้คะแนนถูกต้อง ${drill.correctCount} ข้อ (${drill.accuracyPct}%) พร้อมสร้างสถิติ Combo สูงสุดที่ x${drill.maxStreak} ข้อ${drill.isNewStreakRecord ? " ซึ่งเป็นการทำลายสถิติเดิมของคุณเองด้วย!" : ""}',
      if (drill.accuracy >= 0.85)
        'ความแม่นยำระดับ ${drill.accuracyPct}% ในรอบนี้ถือว่าแข็งแกร่งมากครับ ${strongest != null ? "โดยเฉพาะเรื่อง ${strongest.label} ที่ตอบแม่นถึง ${strongest.accuracyPct}%" : ""} แสดงว่าความรู้ในหมวดนี้เริ่มตกผลึกและดึงมาใช้ได้คล่องแล้ว'
      else if (drill.accuracy >= 0.60)
        'คะแนน ${drill.accuracyPct}% อยู่ในระดับกำลังก่อร่างสร้างฐานที่ดีครับ${strongest != null ? " ส่วนเรื่อง ${strongest.label} (${strongest.accuracyPct}%) ทำได้ดีทีเดียว" : ""}${weakest != null ? " เพียงแค่เข้าไปอุดรอยรั่วในบท ${weakest.label} อีกนิด คะแนนจะข้ามระดับ 80% ได้ไม่ยาก" : ""}'
      else
        'คะแนนรอบนี้ยังอยู่ที่ ${drill.accuracyPct}% ซึ่งไม่ใช่เรื่องน่ากังวลเลยครับ เพราะโหมด Drill ถูกออกแบบมาให้ขุดจุดที่เรายังไม่ชัวร์ขึ้นมาซ่อมก่อนวันสอบจริง ยิ่งเจอจุดผิดในวันนี้มากเท่าไร วันจริงยิ่งพลาดน้อยลงเท่านั้นครับ',
    ];

    final behaviorParagraphs = <String>[
      'จังหวะความเร็วเฉลี่ยรอบนี้อยู่ที่ ${drill.avgSeconds} วินาที/ข้อ (${drill.avgSeconds <= _ocscRealSecondsPerQuestion ? "ไวทันเกณฑ์สนามสอบจริง ก.พ. ที่เฉลี่ย ~108 วิ/ข้อ" : "เริ่มนานกว่าเกณฑ์เฉลี่ยสนามจริงเล็กน้อย ลองฝึกจับจังหวะตัดตัวเลือกให้เร็วขึ้น"})',
      if (drill.hypercorrectionCount > 0)
        'จุดที่ต้องให้ความสำคัญเป็นพิเศษคือ มีอยู่ ${drill.hypercorrectionCount} ข้อที่คุณเลือกแบบ "🎯 มั่นใจ" แต่คำตอบจริงกลับผิด นั่นหมายถึงสมองยังจำเงื่อนไขบางจุดสลับอยู่ ระบบส่งข้อเหล่านี้เข้าแฟลชการ์ดให้ทวนหลักที่ถูกแล้วครับ',
      if (drill.luckyGuessCount > 0)
        'มีอยู่ ${drill.luckyGuessCount} ข้อที่ได้คะแนนจากการ "🎲 เดาถูก" แนะนำให้คลิกกางอ่านคำอธิบายในข้อเหล่านั้นด้านล่างสัก 30 วินาที เพื่อเปลี่ยนแต้มดวงให้เป็นความรู้ถาวรครับ',
      if (drill.slowCount > 0)
        'พบ ${drill.slowCount} ข้อที่ใช้เวลาคิดนานเกิน 90 วินาที หากเจอข้อแบบนี้ในห้องสอบจริง อย่าฝืนจมนานเกิน 2 นาที ให้ปักธงข้ามก่อนเพื่อรักษาคะแนนรวมทั้งชุดนะครับ',
      if (drill.hypercorrectionCount == 0 && drill.luckyGuessCount == 0 && drill.slowCount == 0)
        'สมดุลระหว่างความมั่นใจกับความแม่นยำในรอบนี้ดีมาก ไม่มีกับดักจำผิดหรืออาการติดหล่มเวลานานเกิน 90 วินาทีเลยครับ',
    ];

    final wrongItems = drill.wrongItems;
    final topicParagraphs = <String>[];
    String? callout;
    DiagnosisAction? topicAction;

    if (weakest != null) {
      final isCluster = taxonomy.clusters.containsKey(weakest.key);
      topicParagraphs.add(
        'หัวข้อที่ควรหยิบมาซ่อมต่อมากที่สุดจากรอบนี้คือ "${weakest.label}" ซึ่งได้ความแม่นยำ ${weakest.accuracyPct}% (${weakest.correct}/${weakest.answered} ข้อ, เฉลี่ย ${weakest.avgSeconds.round()} วิ/ข้อ) หากเติมความเข้าใจในเรื่องนี้ให้เกิน 80% คะแนนภาพรวมของคุณจะกระโดดขึ้นอย่างเห็นได้ชัด',
      );
      if (weakest.studyTip != null) {
        callout = 'แนวทางแก้เร็วสำหรับ "${weakest.label}": ${weakest.studyTip}';
      }
      topicAction = DiagnosisAction(
        label: 'ฝึกเจาะเฉพาะ "${weakest.label}" (${state.drillCountLimit} ข้อ)',
        kind: isCluster ? DiagnosisActionKind.drillCluster : DiagnosisActionKind.drillCategory,
        category: isCluster ? taxonomy.clusters[weakest.key]!.family : weakest.category,
        clusterId: isCluster ? weakest.key : null,
      );
    } else if (wrongItems.isNotEmpty) {
      topicParagraphs.add(
        'ความผิดพลาด ${wrongItems.length} ข้อในรอบนี้ไม่ได้กระจุกตัวรุนแรงในบทใดบทหนึ่งเป็นพิเศษ แนะนำให้กดซ่อมเฉพาะ ${wrongItems.length} ข้อที่พลาดทันทีเพื่อปิดช่องว่าง 100% ครับ',
      );
    } else {
      topicParagraphs.add(
        'รอบนี้ทำถูกครบทุกหัวข้อที่เจอ! คุณพร้อมขยับไปลองฝึกหมวดอื่นที่ยังไม่คล่องหรือทดสอบจับเวลาจริงในโหมด Mini Mock 30 ข้อได้เลยครับ',
      );
    }

    final tone = drill.accuracy >= 0.8
        ? Tone.pass
        : drill.accuracy >= 0.6
            ? Tone.flag
            : Tone.miss;

    return ExamDiagnosisReport(
      reportTitle: 'คำวินิจฉัยรอบฝึก • ${drill.scopeLabel}',
      subtitle: 'วิเคราะห์เชิงลึกจากความแม่นยำ ความเร็ว และระดับความมั่นใจ',
      verdictLabel: drill.accuracy >= 0.8
          ? 'แม่นยำสูง (${drill.accuracyPct}%)'
          : drill.accuracy >= 0.6
              ? 'กำลังพัฒนา (${drill.accuracyPct}%)'
              : 'พบจุดต้องซ่อม (${drill.accuracyPct}%)',
      verdictTone: tone,
      executiveSummary: drill.coachHeadline,
      statsChips: [
        ('ความแม่นยำ', '${drill.accuracyPct}% (${drill.correctCount}/${drill.answeredCount})'),
        ('Combo สูงสุด', 'x${drill.maxStreak}'),
        ('สปีดเฉลี่ย', '${drill.avgSeconds} วิ/ข้อ'),
      ],
      chapters: [
        DiagnosisChapter(
          badge: '1. ภาพรวมรอบฝึก',
          headline: drill.coachHeadline,
          paragraphs: ch1,
          tone: tone,
          icon: Icons.insights_rounded,
          action: wrongItems.isNotEmpty
              ? DiagnosisAction(
                  label: 'ซ่อมเฉพาะข้อที่ผิดรอบนี้ (${wrongItems.length} ข้อ)',
                  kind: DiagnosisActionKind.retryWrongItems,
                  customItems: wrongItems,
                )
              : null,
        ),
        DiagnosisChapter(
          badge: '2. จังหวะและความมั่นใจ',
          headline: 'วิเคราะห์ความเร็วต่อข้อและสัญญาณ Hypercorrection',
          paragraphs: behaviorParagraphs,
          tone: drill.hypercorrectionCount > 0 || drill.slowCount > 0 ? Tone.flag : Tone.action,
          icon: Icons.speed_rounded,
          action: drill.hypercorrectionCount > 0
              ? const DiagnosisAction(label: 'ทวนแฟลชการ์ดทันที', kind: DiagnosisActionKind.flashcards)
              : null,
        ),
        DiagnosisChapter(
          badge: '3. ก้าวต่อไปที่ได้ผลสูงสุด',
          headline: weakest != null ? 'แนะนำเจาะลึก: ${weakest.label}' : 'พร้อมลุยระดับถัดไป',
          paragraphs: topicParagraphs,
          callout: callout,
          tone: Tone.pass,
          icon: Icons.gps_fixed_rounded,
          action: topicAction ??
              (wrongItems.isNotEmpty
                  ? DiagnosisAction(
                      label: 'ทบทวนข้อที่ผิดรอบนี้ (${wrongItems.length} ข้อ)',
                      kind: DiagnosisActionKind.retryWrongItems,
                      customItems: wrongItems,
                    )
                  : const DiagnosisAction(label: 'ลองสอบ Mini Mock 30 ข้อ', kind: DiagnosisActionKind.startMock)),
        ),
      ],
    );
  }

  static List<String> _buildActionPlanParagraphs({
    required AppState state,
    required int wrongCount,
    required List<String> failedSubjectNames,
    required bool hasTimeTrap,
    required bool hasPatternAlert,
  }) {
    final days = state.targetDays;
    final paceHint = days <= 14
        ? 'เนื่องจากเหลือเวลาอีกเพียง $days วันก่อนสอบจริง ช่วงนี้ควรงดอ่านเนื้อหาใหม่กว้างๆ แล้วเน้นซ่อมเฉพาะข้อผิดกับจับเวลาจริงให้ชินมือที่สุดครับ'
        : 'ด้วยเวลาเตรียมตัวอีก $days วันสำหรับเป้าหมาย "${state.dreamRole}" คุณยังมีช่วงเวลาทองพอจะปรับพื้นฐานในจุดอ่อนให้กลายเป็นจุดแข็งได้แบบไม่ต้องหักโหมครับ';

    final step1 = wrongCount > 0
        ? 'ขั้นที่ 1 (วันนี้): เก็บกวาดข้อผิดที่มีอยู่ในมือ ($wrongCount ข้อ) ด้วยโหมดล้างตาหรือซ่อมข้อผิด เพื่อให้ความจำเรื่องที่เพิ่งพลาดพลิกกลับมาเป็นคะแนนที่ทำได้ชัวร์'
        : 'ขั้นที่ 1 (วันนี้): รักษาความสม่ำเสมอด้วยชุดฝึกสั้นๆ ${state.drillCountLimit} ข้อแบบสลับ 3 หมวด เพื่อให้สมองตื่นตัวกับการเปลี่ยนบริบทวิชาไวๆ';

    final step2 = failedSubjectNames.isNotEmpty
        ? 'ขั้นที่ 2 (สัปดาห์นี้): จัดสัดส่วนเวลาซ่อม 70% ไปที่วิชา ${failedSubjectNames.join(' และ ')} พร้อมใช้แฟลชการ์ดวันละ 10 ใบ${hasPatternAlert ? " เพื่อตัดวงจรแพทเทิร์นกับดักที่ระบบจับสัญญาณได้" : ""}'
        : 'ขั้นที่ 2 (สัปดาห์นี้): เสริมระยะปลอดภัยในหมวดที่ใกล้เส้นผ่าน + ฝึกข้อคำนวณหรือความเข้าใจให้คล่องขึ้น';

    final step3 = hasTimeTrap
        ? 'ขั้นที่ 3 (สุดสัปดาห์): ฝึกโหมดสปีดลด Time-Trap แล้วปิดท้ายด้วย Mini Mock จับเวลาจริง เพื่อเช็กว่าคุณควบคุมเวลา 90 วินาที/ข้อได้นิ่งขึ้นหรือยัง'
        : 'ขั้นที่ 3 (สุดสัปดาห์): ลงสนามจำลอง Mini Mock หรือ Full e-Exam 100 ข้อ เพื่อตรวจสอบความนิ่งของคะแนนภายใต้แรงกดดันเวลาจริงครับ';

    return [paceHint, '$step1\n• $step2\n• $step3'];
  }
}
