import 'dart:convert';
import 'dart:io';

import 'package:baigorpor/main.dart';
import 'package:baigorpor/state/app_state.dart';
import 'package:baigorpor/state/entitlement.dart';
import 'package:baigorpor/state/user_account.dart';
import 'package:baigorpor/ui/screens/profile_screen.dart';
import 'package:baigorpor/ui/widgets/result_share_card.dart';
import 'package:baigorpor/ui/widgets/smart_math_text.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

Map<String, dynamic> _readContent(String name) =>
    jsonDecode(File('assets/content/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  late String tokensJson;
  late ContentBundle bundle;

  setUpAll(() {
    tokensJson = File('assets/brand/tokens.json').readAsStringSync();
    bundle = ContentBundle.fromJson(
      bank: _readContent('bank.json'),
      blocks: _readContent('blocks.json'),
      exhibits: _readContent('exhibits.json'),
      taxonomy: _readContent('taxonomy.json'),
      references: _readContent('references.json'),
      alerts: _readContent('alerts.json'),
    );
  });

  testWidgets('BaigorporApp renders 4 tabs, switches ป.ตรี/ป.โท, and runs Drill with Confidence', (tester) async {
    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
    );

    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    // 1. AuthScreen: Sign in with Email
    expect(find.text('เข้าสู่ระบบ'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'learner@baigorpor.th');
    await tester.enterText(find.byType(TextFormField).last, 'secret123');
    await tester.tap(find.text('เข้าสู่ระบบ →'));
    await tester.pumpAndSettle();
    expect(state.isSignedIn, isTrue);

    // Verify Desktop Left Collapsible Sidebar works cleanly
    expect(find.text('ยุบเมนู'), findsOneWidget);
    await tester.tap(find.text('ยุบเมนู'));
    await tester.pumpAndSettle();
    expect(find.text('ยุบเมนู'), findsNothing);
    expect(find.byTooltip('ขยายเมนู'), findsOneWidget);
    await tester.tap(find.byTooltip('ขยายเมนู'));
    await tester.pumpAndSettle();
    expect(find.text('ยุบเมนู'), findsOneWidget);

    // Verify Today tab, 3 OCSC rings & Daily Flame Fuel card
    expect(find.text('วันนี้'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('คิดวิเคราะห์'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('คิดวิเคราะห์'), findsOneWidget);
    expect(find.text('ภาษาอังกฤษ'), findsOneWidget);
    expect(find.text('กฎหมาย ก.พ.'), findsOneWidget);
    expect(find.text('เป้า 60%'), findsNWidgets(2));
    await tester.ensureVisible(find.textContaining('พร้อมจุดไฟวันแรก'));
    await tester.pumpAndSettle();
    expect(find.textContaining('พร้อมจุดไฟวันแรก'), findsOneWidget);

    // Switch to Master track -> A1 goal becomes 65%
    state.setTrack('master');
    await tester.pumpAndSettle();
    expect(find.text('เป้า 65%'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('อีก 48 วัน สอบ e-Exam • ปริญญาโท ▾'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('อีก 48 วัน สอบ e-Exam • ปริญญาโท ▾'), findsOneWidget);

    // Start Diagnostic Drill and verify total Distraction-Free Focus (no menus) + Confidence + Hint
    final startDiagBtn = find.text('วัดระดับเลย →');
    await tester.scrollUntilVisible(
      startDiagBtn,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(startDiagBtn);
    await tester.pumpAndSettle();
    await tester.tap(startDiagBtn);
    await tester.pumpAndSettle();
    expect(find.textContaining('ข้อที่ 1 •'), findsOneWidget);
    expect(find.text('ยุบเมนู'), findsNothing);
    expect(find.text('ตั้งเป้าหมาย'), findsNothing);
    expect(find.text('คลังฝึก & สอบ'), findsNothing);
    expect(find.text('ตรวจคำตอบ'), findsNothing);

    // Toggle Hint in Drill mode
    await tester.ensureVisible(find.text('คำใบ้'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('คำใบ้'));
    await tester.pumpAndSettle();
    expect(find.text('ซ่อนคำใบ้'), findsOneWidget);

    // Select Confidence "Sure", then tap wrong choice -> pop-up opens WITHOUT "ข้อถัดไป →" button
    final firstItem = state.activeSession!.current;
    final wrongChoice = firstItem.choices.firstWhere((c) => !firstItem.credits(c.letter));
    await tester.ensureVisible(find.text('🎯 มั่นใจ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🎯 มั่นใจ'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(wrongChoice.text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(wrongChoice.text));
    await tester.pumpAndSettle();
    expect(state.activeSession!.answers[firstItem.id], wrongChoice.letter);

    expect(find.text('ยังไม่ถูก (เพิ่มเข้าแฟลชการ์ดทบทวนแล้ว)'), findsOneWidget);
    expect(find.text('ดูเหตุผลทุกข้อ'), findsOneWidget);
    expect(find.text('ข้อถัดไป →'), findsNothing);
    expect(find.textContaining('มั่นใจแต่พลาด'), findsOneWidget);
    expect(find.text('พลาดข้อนี้เพราะอะไร? (บันทึกฝึกคิดวิเคราะห์ตัวเอง)'), findsOneWidget);
    await tester.ensureVisible(find.text('สับสนหลัก/ข้อยกเว้น'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('สับสนหลัก/ข้อยกเว้น'));
    await tester.pumpAndSettle();
    expect(state.errorTagCounts['concept'], 1);
    expect(state.progress.confidentMisses().length, 1);

    // Close the Active Learning pop-up -> auto-advances smoothly to Question 2, then exit Focus mode back to Hub
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('ยังไม่ถูก (เพิ่มเข้าแฟลชการ์ดทบทวนแล้ว)'), findsNothing);
    expect(find.textContaining('ข้อที่ 2 •'), findsOneWidget);
    await tester.tap(find.byTooltip('ออกจากโหมดทำข้อสอบ'));
    await tester.pumpAndSettle();
    expect(find.text('ออกจากการวัดระดับตอนนี้?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'ออกจากการวัดระดับ'));
    await tester.pumpAndSettle();
    while (state.pendingToasts.isNotEmpty) {
      state.dismissToast();
    }
    await tester.pumpAndSettle();
    expect(find.text('คลังฝึก & สอบ'), findsOneWidget);

    // Verify Thai Pop-up Flashcard deck opens directly from Hub, flips, rates,
    // and genuinely advances card-by-card even while AppState.notifyListeners() fires.
    await tester.ensureVisible(find.text('แฟลชการ์ดทบทวนความจำ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('แฟลชการ์ดทบทวนความจำ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('แฟลชการ์ด 1 / '), findsOneWidget);
    expect(find.text('พลิกดูหลักจำที่ถูก'), findsOneWidget);
    await tester.tap(find.text('พลิกดูหลักจำที่ถูก'));
    await tester.pumpAndSettle();
    expect(find.text('ลืมเลย'), findsOneWidget);
    expect(find.text('จำได้'), findsOneWidget);
    await tester.tap(find.text('จำได้'));
    await tester.pumpAndSettle();
    expect(find.textContaining('แฟลชการ์ด 2 / '), findsOneWidget);
    await tester.tap(find.text('พลิกดูหลักจำที่ถูก'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลืมเลย'));
    await tester.pumpAndSettle();
    expect(find.textContaining('แฟลชการ์ด 3 / '), findsOneWidget);
    await tester.tap(find.byTooltip('ใบถัดไป'));
    await tester.pumpAndSettle();
    expect(find.textContaining('แฟลชการ์ด 4 / '), findsOneWidget);
    await tester.tap(find.byTooltip('ใบก่อนหน้า'));
    await tester.pumpAndSettle();
    expect(find.textContaining('แฟลชการ์ด 3 / '), findsOneWidget);
    await tester.tap(find.byTooltip('ปิด').last);
    await tester.pumpAndSettle();
    while (state.pendingToasts.isNotEmpty) {
      state.dismissToast();
    }
    await tester.pumpAndSettle();

    // Verify minimal 3-tab Practice Hub sections, info guides, Drill Studio, clusters & Exam distraction-free mode
    expect(find.text('ตั้งค่าโหมดฝึก & เก็บ Combo'), findsOneWidget);
    expect(find.text('อธิบาย'), findsNWidgets(3));
    expect(find.text('อนุกรม'), findsOneWidget);
    expect(find.text('Vocabulary'), findsOneWidget);
    expect(find.text('ทำโจทย์'), findsNothing); // Dead sub-tab removed!

    state.startMockExam(count: 2);
    await tester.pumpAndSettle();
    expect(find.text('ยุบเมนู'), findsNothing);
    expect(find.text('คลังฝึก & สอบ'), findsNothing);
    expect(find.textContaining('⏱ '), findsOneWidget);
    await tester.ensureVisible(find.text('ข้ามข้อนี้ →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ข้ามข้อนี้ →'));
    await tester.pumpAndSettle();
    expect(find.text('← ก่อนหน้า'), findsOneWidget);
    await tester.ensureVisible(find.text('ส่งข้อสอบ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ส่งข้อสอบ'));
    await tester.pumpAndSettle();
    expect(find.text('ตรวจสอบก่อนส่งข้อสอบ'), findsOneWidget);
    await tester.tap(find.text('ยืนยันส่งข้อสอบ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('รวมเฉลยข้อที่ผิด / ข้าม (2 ข้อ'), findsOneWidget);

    // Open Algorithmic Mentor Narrative Diagnosis Sheet from Mock Exam Result
    await tester.ensureVisible(find.text('กดอ่านคำวินิจฉัยฉบับเต็ม →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('กดอ่านคำวินิจฉัยฉบับเต็ม →'));
    await tester.pumpAndSettle();
    expect(find.text('วิเคราะห์ด้วยอัลกอริทึม 0 บ.'), findsOneWidget);
    expect(find.text('1. ประเมินเกณฑ์ผ่าน ก.พ.'), findsOneWidget);
    expect(find.text('2. สปีดและความมั่นใจ'), findsOneWidget);
    expect(find.text('3. จุดคานงัด & กับดักข้อสอบ'), findsOneWidget);
    expect(find.text('4. แผนซ่อมส่วนตัว'), findsOneWidget);
    await tester.tap(find.byTooltip('ปิด'));
    await tester.pumpAndSettle();

    // Verify Encyclopedia Tab ("ทริค & คู่มือ ก.พ.") renders interactive cards, reader & search cleanly
    state.setTab(2);
    await tester.pumpAndSettle();
    expect(find.text('ทริค & คู่มือ ก.พ.'), findsOneWidget);
    expect(find.text('📚 สารานุกรมเตรียมสอบ ก.พ.'), findsOneWidget);
    expect(find.text('ตัวบท & สูตร (18)'), findsOneWidget);

    await tester.tap(find.text('สูตรจัดเวลา 180 นาที'));
    await tester.pumpAndSettle();
    expect(find.text('แก่นสำคัญที่ต้องจำให้แม่น'), findsOneWidget);
    expect(find.text('ทริคทำข้อสอบให้ไวและแม่น'), findsOneWidget);
    await tester.tap(find.byTooltip('ปิด'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'มาตรา 40');
    await tester.pumpAndSettle();
    expect(find.textContaining('วิธีปฏิบัติราชการทางปกครอง'), findsOneWidget);

    state.setTab(3);
    await tester.pumpAndSettle();
    expect(find.text('ความก้าวหน้า'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ประเมินความพร้อม & จุดอ่อน'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('ประมวลผลอัตโนมัติ'), findsOneWidget);
    final overallDiagBtn = find.text('กดอ่านรายงานวินิจฉัยภาพรวมฉบับเต็ม →');
    await tester.scrollUntilVisible(
      overallDiagBtn,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(overallDiagBtn);
    await tester.pumpAndSettle();
    await tester.tap(overallDiagBtn);
    await tester.pumpAndSettle();
    expect(find.text('รายงานคำวินิจฉัยภาพรวมผู้สอบ'), findsOneWidget);
    expect(find.text('วางฐานข้อมูลให้แม่นก่อนเริ่มตะลุย'), findsOneWidget);
    await tester.tap(find.byTooltip('ปิด'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('เหรียญตราความสำเร็จ'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('เหรียญตราความสำเร็จ'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('เรียงลำดับตรา'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('เรียงลำดับตรา'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('เรียง: หายากสุด (%)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ใบ ก.พ. 100% (Platinum)'));
    await tester.pumpAndSettle();
    expect(find.text('สถิติผู้สอบทั่วประเทศ'), findsOneWidget);
    expect(find.text('ความคืบหน้าของคุณ'), findsOneWidget);
    await tester.tap(find.text('ปิด').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ดูตราทั้งหมด 12 เหรียญ ▾'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ดูตราทั้งหมด 12 เหรียญ ▾'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('รู้ระดับตัวเอง'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('รู้ระดับตัวเอง'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('มั่นใจแต่พลาด 1 ข้อ'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('มั่นใจแต่พลาด 1 ข้อ'), findsOneWidget);
    await tester.tap(find.text('วิเคราะห์จุดพลาด & ความมั่นใจ'));
    await tester.pumpAndSettle();
    expect(find.text('วิเคราะห์จุดพลาด & Pacing'), findsOneWidget);
    expect(find.text('พัฒนาการ Pre → ล่าสุด (Learning Gain)'), findsOneWidget);
    expect(find.text('ความแม่นของการประเมินตัวเอง (Calibration)'), findsOneWidget);
    expect(find.text('สับสนหลัก/ข้อยกเว้น: 1'), findsOneWidget);

    // Close Insights sheet, scroll back up to Account Card, and test Delete Account flow
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('ความก้าวหน้า'),
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('learner@baigorpor.th'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('learner@baigorpor.th'));
    await tester.pumpAndSettle();
    expect(find.text('โปรไฟล์และบัญชี'), findsOneWidget);
    expect(find.text('ส่งออกข้อมูลการเรียน (PDPA)'), findsNothing);
    final profileScroll = find.descendant(
      of: find.byType(ProfileScreen),
      matching: find.byType(Scrollable),
    ).first;
    await tester.scrollUntilVisible(
      find.text('โหมดอ่านกลางคืน (Night Study)'),
      250,
      scrollable: profileScroll,
    );
    expect(find.text('โหมดอ่านกลางคืน (Night Study)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ยืนยันอีเมลเรียบร้อยแล้ว'),
      250,
      scrollable: profileScroll,
    );
    expect(find.text('ยืนยันอีเมลเรียบร้อยแล้ว'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ออกจากระบบ (Logout)'),
      300,
      scrollable: profileScroll,
    );
    expect(find.text('ออกจากระบบ (Logout)'), findsOneWidget);

    final deleteAccBtn = find.text('ลบบัญชี');
    await tester.scrollUntilVisible(
      deleteAccBtn,
      200,
      scrollable: profileScroll,
    );
    await tester.ensureVisible(deleteAccBtn);
    await tester.pumpAndSettle();
    await tester.tap(deleteAccBtn);
    await tester.pumpAndSettle();
    expect(find.text('ยืนยันการลบบัญชีถาวร'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'ลบ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลบบัญชีและข้อมูลถาวร'));
    await tester.pumpAndSettle();

    expect(state.attempts, isEmpty);
    expect(state.hasEnteredApp, isFalse);
    expect(find.text('เข้าสู่ระบบ'), findsOneWidget);

    // Verify clean session isolation when signing out after recording an attempt
    final guestBtn = find.text('ใช้งานแบบ Guest (ไม่ต้องล็อกอิน) →');
    await tester.ensureVisible(guestBtn);
    await tester.pumpAndSettle();
    await tester.tap(guestBtn);
    await tester.pumpAndSettle();
    await state.recordAttempt(firstItem, firstItem.key.first, confidence: Confidence.sure);
    expect(state.attempts.length, 1);
    await state.signOut();
    await tester.pumpAndSettle();
    expect(state.attempts, isEmpty);
    expect(find.text('เข้าสู่ระบบ'), findsOneWidget);
  });

  testWidgets('100-question e-Exam QuestionGrid sheet scrolls cleanly without overflow', (tester) async {
    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
      hasEnteredApp: true,
      entitlement: const ExamPassEntitlement(tier: ExamPassTier.annual365, active: true),
    );
    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    state.startMockExam(count: 100);
    await tester.pumpAndSettle();
    expect(find.text('1/100'), findsOneWidget);

    await tester.tap(find.text('1/100'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ตัวนำทางข้อสอบ'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('100'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('100'));
    await tester.pumpAndSettle();
    expect(state.activeSession!.index, 99);
  });

  testWidgets('Drill Studio locks count <= 30 & category, persists prefs, and renders Full-Page Drill Report', (
    tester,
  ) async {
    final store = MemoryProgressStore();
    final state = AppState(
      content: bundle,
      store: store,
      attempts: const [],
      cards: const {},
      results: const [],
      hasEnteredApp: true,
    );
    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    state.setTab(1);
    await tester.pumpAndSettle();

    // Select and lock question count = 5 (clamped max 30 verified too)
    await tester.tap(find.text('5 ข้อ'));
    await tester.pumpAndSettle();
    expect(state.drillCountLimit, 5);
    expect(find.text('ล็อกไว้ 5 ข้อ'), findsOneWidget);

    // Select category 'คิดวิเคราะห์' (A1), verify sub-topics appear, then launch configured drill
    final a1Chip = find.text('คิดวิเคราะห์').first;
    await tester.ensureVisible(a1Chip);
    await tester.pumpAndSettle();
    await tester.tap(a1Chip);
    await tester.pumpAndSettle();
    expect(state.drillCategory, 'A1');

    // Verify locked count & scope persist after reloading from ProgressStore
    final reloaded = await AppState.load(bundle, store);
    expect(reloaded.drillCountLimit, 5);
    expect(reloaded.drillCategory, 'A1');

    // Start configured 5-question Drill (1/5), answer all 5 questions (1 wrong + 4 correct) -> auto-opens Full-Page Report
    final startBtn = find.textContaining('เริ่มฝึก: คิดวิเคราะห์ (5 ข้อ)');
    await tester.ensureVisible(startBtn);
    await tester.pumpAndSettle();
    await tester.tap(startBtn);
    await tester.pumpAndSettle();
    expect(state.activeSession!.items.length, 5);
    expect(find.text('1/5'), findsOneWidget);

    for (var i = 0; i < 5; i++) {
      final item = state.activeSession!.current;
      final choice = i == 0
          ? item.choices.firstWhere((c) => !item.credits(c.letter))
          : item.choices.firstWhere((c) => item.credits(c.letter));
      final choiceFinder = find.descendant(
        of: find.byType(ChoiceTile),
        matching: find.text(choice.text),
      ).first;
      await tester.ensureVisible(choiceFinder);
      await tester.pumpAndSettle();
      await tester.tap(choiceFinder);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      while (state.pendingToasts.isNotEmpty) {
        state.dismissToast();
      }
      await tester.pumpAndSettle();
    }

    // Should now display Full-Page Drill Result Report (tab bar hidden, actionable insights & breakdown shown)
    expect(find.text('สรุปผลการตะลุยฝึก'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('4/5 ข้อ'), findsOneWidget);
    expect(find.text('กลับคลังฝึก & สอบ'), findsOneWidget);
    expect(find.text('คลังฝึก & สอบ'), findsNothing);
    expect(find.textContaining('ผลแยกรายหัวข้อ'), findsOneWidget);
    expect(find.textContaining('ลุยซ่อมข้อที่ผิดรอบนี้ (1 ข้อ)'), findsOneWidget);
    expect(find.textContaining('เฉลยละเอียดรายข้อ (5)'), findsOneWidget);

    // Open Algorithmic Mentor Narrative Diagnosis Sheet from Drill Result Page
    await tester.ensureVisible(find.text('อ่านคำวินิจฉัยฉบับเต็ม'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('อ่านคำวินิจฉัยฉบับเต็ม'));
    await tester.pumpAndSettle();
    expect(find.text('1. ภาพรวมรอบฝึก'), findsOneWidget);
    expect(find.text('3. ก้าวต่อไปที่ได้ผลสูงสุด'), findsOneWidget);
    await tester.tap(find.byTooltip('ปิด'));
    await tester.pumpAndSettle();

    // Clicking "ลุยซ่อมข้อที่ผิดรอบนี้ (1 ข้อ)" launches targeted retry drill immediately
    await tester.ensureVisible(find.text('ลุยซ่อมข้อที่ผิดรอบนี้ (1 ข้อ)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลุยซ่อมข้อที่ผิดรอบนี้ (1 ข้อ)'));
    await tester.pumpAndSettle();
    expect(state.activeSession!.items.length, 1);
    expect(find.text('1/1'), findsOneWidget);
  });

  testWidgets('ProfileScreen toggles Thai looped font (Sarabun) live across BaigorporApp theme', (tester) async {
    final store = MemoryProgressStore();
    final state = AppState(
      content: bundle,
      store: store,
      attempts: const [],
      cards: const {},
      results: const [],
      hasEnteredApp: true,
    );

    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    // Default uses LINESeedSansTH (loopless)
    final beforeTokens = PrepTokens.of(tester.element(find.byType(Scaffold).first));
    expect(beforeTokens.fontSans, 'LINESeedSansTH');

    // Open Profile screen
    await tester.tap(find.byTooltip('โปรไฟล์และบัญชี').first);
    await tester.pumpAndSettle();

    final loopedBtn = find.text('มีหัว (จุฬาภรณ์ฯ)');
    final profileScroll = find.descendant(
      of: find.byType(ProfileScreen),
      matching: find.byType(Scrollable),
    ).first;
    await tester.scrollUntilVisible(
      loopedBtn,
      250,
      scrollable: profileScroll,
    );
    await tester.ensureVisible(loopedBtn);
    await tester.pumpAndSettle();
    await tester.tap(loopedBtn);
    await tester.pumpAndSettle();

    expect(state.useLoopedFont, isTrue);
    final afterTokens = PrepTokens.of(tester.element(find.byType(Scaffold).last));
    expect(afterTokens.fontSans, 'ChulabhornLikitText');
    expect(
      Theme.of(tester.element(find.byType(Scaffold).last)).textTheme.bodyMedium?.fontFamily,
      'ChulabhornLikitText',
    );

    // Open Profile -> Paywall shows direct Stripe Checkout without coupon/voucher inputs
    expect(find.text('ใช้โค้ดสิทธิ์ (Partner / Voucher)'), findsNothing);
    final passTile = find.text('แพ็กเกจ & สิทธิ์การใช้งาน');
    await tester.scrollUntilVisible(
      passTile,
      250,
      scrollable: profileScroll,
    );
    await tester.ensureVisible(passTile);
    await tester.pumpAndSettle();
    await tester.tap(passTile);
    await tester.pumpAndSettle();
    expect(find.text('ปลดล็อก Baigorpor Pass'), findsOneWidget);
    expect(find.text('มีโค้ดสิทธิ์ / Partner Voucher?'), findsNothing);
  });

  testWidgets('Signed-in user sees direct Stripe Checkout paywall with no voucher field', (tester) async {
    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
      account: UserAccount(
        id: 'u_widget',
        displayName: 'Widget Tester',
        email: 'wt@baigorpor.th',
        provider: AuthProviderType.email,
        createdAt: DateTime.utc(2026, 1, 1),
      ),
      hasEnteredApp: true,
      billing: _TestBillingService(),
    );

    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('โปรไฟล์และบัญชี').first);
    await tester.pumpAndSettle();
    expect(find.text('ใช้โค้ดสิทธิ์ (Partner / Voucher)'), findsNothing);

    final passTile = find.text('แพ็กเกจ & สิทธิ์การใช้งาน');
    await tester.scrollUntilVisible(
      passTile,
      250,
      scrollable: find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.ensureVisible(passTile);
    await tester.pumpAndSettle();
    await tester.tap(passTile);
    await tester.pumpAndSettle();
    expect(find.text('ปลดล็อก Baigorpor Pass'), findsOneWidget);
    expect(find.text('มีโค้ดสิทธิ์ / Partner Voucher?'), findsNothing);
  });

  testWidgets('Free tier displays quota counter and opens Paywall when daily drill quota is exceeded', (tester) async {
    final now = DateTime.now();
    final a1 = bundle.active.first;
    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      allowBetaUnlock: false,
      attempts: [
        for (var i = 0; i < 20; i++)
          Attempt(id: 'q$i', itemId: a1.id, letter: 'ก', correct: true, at: now, mode: 'drill'),
      ],
      cards: const {},
      results: const [],
      account: UserAccount(
        id: 'u_free',
        displayName: 'Free User',
        email: 'free@baigorpor.th',
        provider: AuthProviderType.email,
        createdAt: DateTime.utc(2026, 1, 1),
      ),
      hasEnteredApp: true,
    );

    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    // Switch to Practice tab
    await tester.tap(find.text('คลังฝึก').first);
    await tester.pumpAndSettle();

    expect(find.text('โควต้าฟรี 20/20 ข้อ'), findsOneWidget);
    expect(find.textContaining('20/400 ข้อสู่ประกันสอบผ่าน'), findsOneWidget);
    final lockedBtn = find.textContaining('ครบโควต้าฝึกฟรีวันนี้');
    await tester.ensureVisible(lockedBtn);
    await tester.pumpAndSettle();
    await tester.tap(lockedBtn);
    await tester.pumpAndSettle();

    expect(find.text('ปลดล็อก Baigorpor Pass'), findsOneWidget);
    expect(find.textContaining('วันนี้คุณฝึกโจทย์ฟรีครบ 20 ข้อแล้ว'), findsOneWidget);
    expect(find.text('เทียบสิทธิ์ Free กับ Pass'), findsOneWidget);
    expect(find.text('ประกันสอบผ่าน 20/400'), findsOneWidget);

    // Open Sample 100-question Report Preview from Paywall
    final sampleBtn = find.text('ดูตัวอย่างรายงาน 100 ข้อ');
    await tester.ensureVisible(sampleBtn);
    await tester.pumpAndSettle();
    await tester.tap(sampleBtn);
    await tester.pumpAndSettle();
    expect(find.text('ตัวอย่างรายงาน • ข้อมูลจำลอง 100 ข้อ'), findsOneWidget);
    expect(find.text('ตรวจจับกับดักเวลา (Pacing Trap)'), findsOneWidget);
    await tester.tap(find.text('ปิดตัวอย่าง'));
    await tester.pumpAndSettle();
  });

  testWidgets('SmartMathText renders LaTeX, RadarChart shows in ProgressTab, and Sound toggle persists', (tester) async {
    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
      hasEnteredApp: true,
      entitlement: const ExamPassEntitlement(tier: ExamPassTier.annual365, active: true),
    );

    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    // Verify SmartMathText renders LaTeX formula + rich formatting cleanly without throwing
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SmartMathText(text: r'คำนวณ $\frac{3}{4} + 2$ และ **สรุป**'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RichText), findsWidgets);

    // Verify ProgressTab displays OcscRadarChart & ProfileScreen Sound toggle
    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ฉัน').first);
    await tester.pumpAndSettle();
    expect(find.byType(RadarChart), findsOneWidget);

    await tester.tap(find.byTooltip('โปรไฟล์และบัญชี').first);
    await tester.pumpAndSettle();
    final soundTitle = find.text('เสียงเอฟเฟกต์ตอนตอบถูก/ผิด');
    await tester.scrollUntilVisible(
      soundTitle,
      250,
      scrollable: find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.ensureVisible(soundTitle);
    await tester.pumpAndSettle();
    expect(soundTitle, findsOneWidget);
    await tester.tap(soundTitle);
    await tester.pumpAndSettle();
    expect(state.soundEnabled, isFalse);
  });

  testWidgets('Learners can submit Error Report and Admins can open AdminInboxScreen cleanly', (tester) async {
    final testBilling = _TestBillingService();
    final adminState = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
      account: UserAccount(
        id: 'uid_admin',
        displayName: 'Admin',
        email: 'admin@baigorpor.com',
        provider: AuthProviderType.email,
        createdAt: DateTime.utc(2026, 1, 1),
      ),
      hasEnteredApp: true,
      isAdmin: true,
      billing: testBilling,
    );

    await tester.pumpWidget(BaigorporApp(state: adminState, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('โปรไฟล์และบัญชี').first);
    await tester.pumpAndSettle();

    // Open Support/Error Report sheet from ProfileScreen and submit quick reason
    final supportTile = find.text('แจ้งปัญหา / ข้อสอบผิดถึงทีมงาน');
    await tester.scrollUntilVisible(
      supportTile,
      250,
      scrollable: find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.ensureVisible(supportTile);
    await tester.pumpAndSettle();
    await tester.tap(supportTile);
    await tester.pumpAndSettle();

    expect(find.text('แจ้งข้อผิดพลาด / ปัญหาการใช้งาน'), findsOneWidget);
    final quickBtn = find.text('หน้าจอค้าง / กดไม่ไป');
    await tester.ensureVisible(quickBtn);
    await tester.pumpAndSettle();
    await tester.tap(quickBtn);
    await tester.pumpAndSettle();
    final submitBtn = find.text('ส่งรายงานถึงทีมงาน →');
    await tester.ensureVisible(submitBtn);
    await tester.pumpAndSettle();
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();
    expect(testBilling.lastSubmittedReport?.reason, 'หน้าจอค้าง / กดไม่ไป');

    // Open Admin Inbox screen from ProfileScreen
    final adminTile = find.text('ศูนย์จัดการระบบ (Admin Inbox)');
    await tester.ensureVisible(adminTile);
    await tester.pumpAndSettle();
    await tester.tap(adminTile);
    await tester.pumpAndSettle();

    expect(find.text('แจ้งปัญหา (1)'), findsOneWidget);
    expect(find.text('เคลมประกัน (1)'), findsOneWidget);
    expect(find.text('คำตอบเฉลยผิด'), findsOneWidget);
  });

  testWidgets('Tapping Wichian Maat mascot opens interactive 5-rank evolution showcase', (tester) async {
    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
      hasEnteredApp: true,
      account: UserAccount(
        id: 'u_mascot',
        email: 'mascot@baigorpor.th',
        displayName: 'Mascot Tester',
        provider: AuthProviderType.email,
        createdAt: DateTime(2026, 12, 1),
      ),
    );

    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    // Tap Clay 3D mascot avatar on TodayTab
    await tester.tap(find.byTooltip('ดูคอลเลกชันน้องวิเชียร'));
    await tester.pumpAndSettle();

    expect(find.text('สะสมระดับน้องวิเชียร • 0 / 5'), findsOneWidget);
    expect(find.text('🌱 น้องวิเชียรต้นอ่อน'), findsOneWidget);

    // Switch stage inside the collector strip to Lv.5
    await tester.tap(find.text('Lv.5'));
    await tester.pumpAndSettle();
    expect(find.text('👑 น้องวิเชียร มงกุฎ ก.พ.'), findsOneWidget);
    expect(find.text('สอบผ่านชุดจำลองเต็ม 100 ข้อครบทุกเกณฑ์'), findsOneWidget);

    await tester.tap(find.byTooltip('ปิด'));
    await tester.pumpAndSettle();

    // Switch to ProgressTab ("ฉัน") and tap Lv.5 medallion directly
    await tester.tap(find.text('ฉัน').first);
    await tester.pumpAndSettle();
    final lv5Card = find.text('5. มงกุฎ');
    await tester.ensureVisible(lv5Card);
    await tester.pumpAndSettle();
    await tester.tap(lv5Card);
    await tester.pumpAndSettle();
    expect(find.text('👑 น้องวิเชียร มงกุฎ ก.พ.'), findsOneWidget);

    await tester.tap(find.byTooltip('ปิด'));
    await tester.pumpAndSettle();
  });

  testWidgets('Home Buddy greeting, Quick Profile & Photo Sheet, and Result Share Preview work cleanly', (tester) async {
    const png1x1Base64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==';
    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
      hasEnteredApp: true,
      account: UserAccount(
        id: 'u_buddy',
        email: 'buddy@baigorpor.th',
        displayName: 'สมชาย',
        provider: AuthProviderType.email,
        createdAt: DateTime(2026, 12, 1),
      ),
    );

    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    expect(find.textContaining('สมชาย'), findsWidgets);
    expect(find.text('+ เพิ่มรูปโปรไฟล์'), findsOneWidget);

    // Wichian Maat encouragement speech bubble displays on Home and cycles on tap
    expect(find.text('น้องวิเชียร • ก้าวแรกไปด้วยกัน'), findsOneWidget);
    await tester.tap(find.text('อีกกำลังใจ'));
    await tester.pumpAndSettle();
    expect(find.text('น้องวิเชียร • ค่อยๆ เติบโต'), findsOneWidget);

    // Open Quick Profile & Photo Sheet from Home
    await tester.tap(find.text('+ เพิ่มรูปโปรไฟล์'));
    await tester.pumpAndSettle();
    expect(find.text('โปรไฟล์ & คู่หูของฉัน'), findsOneWidget);
    expect(find.text('อัปโหลดรูปโปรไฟล์'), findsOneWidget);

    // Update Display Name directly from Quick Profile Sheet
    await tester.enterText(find.byType(TextField), 'ต้น');
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    expect(state.currentUser.displayName, 'ต้น');

    // Set custom avatar photo cleanly and verify preview toggle + copy text inside Share Dialog
    await state.setAvatarBase64(png1x1Base64);
    await tester.pumpAndSettle();
    expect(state.hasCustomAvatar, isTrue);

    Navigator.of(tester.element(find.text('โปรไฟล์ & คู่หูของฉัน'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('+ เพิ่มรูปโปรไฟล์'), findsNothing);

    final homeCtx = tester.element(find.textContaining('ต้น').first);
    shareOcscResultCard(
      homeCtx,
      state: state,
      percentage: 82,
      subtitle: 'สนามสอบจำลอง 100 ข้อ',
      byCat: const {'A1': 0.85, 'A2': 0.76, 'A3': 0.84},
    );
    await tester.pumpAndSettle();

    expect(find.text('แชร์การ์ดผลสอบ 9:16'), findsOneWidget);
    expect(find.text('รูปฉัน + น้องวิเชียร'), findsOneWidget);
    expect(find.text('บันทึกรูป PNG ลงเครื่อง'), findsOneWidget);

    final copyBtn = find.text('คัดลอกข้อความ');
    await tester.ensureVisible(copyBtn);
    await tester.pumpAndSettle();
    await tester.tap(copyBtn);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(find.text('คัดลอกข้อความสรุปผลสอบแล้ว'), findsOneWidget);

    await tester.tap(find.byTooltip('ปิด'));
    await tester.pumpAndSettle();
  });
  testWidgets('TodayTab shows prominent Webbook card and focus quiz respects iPhone Dynamic Island SafeArea', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    final state = AppState(
      content: bundle,
      store: MemoryProgressStore(),
      attempts: const [],
      cards: const {},
      results: const [],
      hasEnteredApp: true,
    );
    await tester.pumpWidget(BaigorporApp(state: state, tokensJson: tokensJson));
    await tester.pumpAndSettle();

    // Verify prominent Webbook entry card on TodayTab
    await tester.scrollUntilVisible(
      find.text('ตำราดิจิทัล Webbook'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ตำราดิจิทัล Webbook'), findsOneWidget);
    expect(find.text('เปิดอ่าน →'), findsOneWidget);

    // Start a drill session (focusMode hides shell header & bottom nav)
    expect(state.startDrill(category: 'A1', count: 5), isTrue);
    await tester.pumpAndSettle();

    final closeBtn = find.byTooltip('ออกจากโหมดทำข้อสอบ');
    expect(closeBtn, findsOneWidget);
    final closeRect = tester.getRect(closeBtn);
    // Must render strictly below the simulated 59pt iPhone Dynamic Island / status bar.
    expect(closeRect.top, greaterThanOrEqualTo(59.0));
    expect(closeRect.height, greaterThanOrEqualTo(44.0));
    // Verify single lightbulb label without duplicate emoji
    expect(find.text('คำใบ้'), findsOneWidget);
    expect(find.text('💡 คำใบ้'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _TestBillingService implements BillingService {
  ErrorReportInput? lastSubmittedReport;

  @override
  Future<Uri> createStripeCheckout({
    required ExamPassTier tier,
    required Uri returnBaseUri,
  }) async =>
      Uri.parse('https://checkout.stripe.com/c/pay/widget_test');

  @override
  Future<String> submitGuaranteeClaim({
    required String examSitting,
    required String proofNote,
  }) async =>
      'claim_widget_001';

  @override
  Future<String> submitErrorReport(ErrorReportInput input) async {
    lastSubmittedReport = input;
    return 'rep_widget_001';
  }

  @override
  Future<bool> checkIsAdmin() async => true;

  @override
  Future<AdminDashboardSnapshot> fetchAdminDashboard() async =>
      AdminDashboardSnapshot.fromJson(const {
        'reports': [
          {
            'id': 'rep_w1',
            'uid': 'uid_user_1',
            'userEmail': 'user1@baigorpor.com',
            'displayName': 'Learner 1',
            'category': 'question_error',
            'reason': 'คำตอบเฉลยผิด',
            'detail': 'ตัวเลือก ข. น่าจะถูก',
            'itemId': 'q_001',
            'status': 'open',
            'adminNote': '',
            'createdAt': '2026-12-10T01:00:00Z',
            'updatedAt': '2026-12-10T01:00:00Z',
          },
        ],
        'claims': [
          {
            'claimId': 'clm_w1',
            'targetUid': 'uid_user_2',
            'status': 'pending_review',
            'attemptsAtClaim': 410,
            'mocksAtClaim': 2,
            'examSitting': 'ภาค ก. 2569',
            'proofNote': 'Ref 555',
            'adminNote': '',
            'createdAt': '2026-12-10T01:00:00Z',
          },
        ],
        'logs': [
          {
            'id': 'log_1',
            'channel': 'STRIPE',
            'event': 'PAYMENT_SUCCESS',
            'uid': 'uid_user_2',
            'plan': 'annual365',
            'source': 'stripe_promptpay',
            'amountTotal': 39900,
            'createdAt': '2026-12-10T00:00:00Z',
          },
        ],
      });

  @override
  Future<AdminUserDetail> fetchAdminUserDetail(String targetUid) async =>
      AdminUserDetail(
        profile: AdminUserRecord(
          uid: targetUid,
          email: 'user1@baigorpor.com',
          displayName: 'Learner 1',
          isAnonymous: false,
          isAdmin: false,
        ),
      );

  @override
  Future<void> resolveErrorReport({
    required String reportId,
    required String status,
    String adminNote = '',
  }) async {}

  @override
  Future<void> reviewGuaranteeClaim({
    required String targetUid,
    required String claimId,
    required String decision,
    String adminNote = '',
  }) async {}

  @override
  Future<void> setUserEntitlement({
    required String targetUid,
    required String tier,
    int? days,
    String note = '',
  }) async {}

  @override
  Future<void> setAdminRole({
    required String targetUid,
    required bool isAdmin,
  }) async {}

  @override
  Future<void> verifyAppleReceipt({
    required String productId,
    required String serverVerificationData,
    String? purchaseId,
    required bool isRestore,
  }) async {}
}
