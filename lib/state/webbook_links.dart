import 'package:url_launcher/url_launcher.dart';

/// Single source of truth for deep-links from the Baigorpor Flutter app
/// into the live digital textbook at `https://book.baigorpor.com`.
class WebbookLink {
  const WebbookLink({
    required this.url,
    required this.label,
  });

  final String url;
  final String label;
}

class WebbookLinks {
  const WebbookLinks._();

  static const String baseUrl = 'https://book.baigorpor.com';
  static const int totalChapters = 21;

  static const WebbookLink home = WebbookLink(
    url: baseUrl,
    label: 'เปิดตำราดิจิทัล (Webbook)',
  );

  static const Map<String, WebbookLink> _byEncyclopediaId = {
    'STRAT_STRUCTURE': WebbookLink(
      url: '$baseUrl/books/reasoning/read/00-01-ocsc-2570-complete-handbook',
      label: 'คู่มือโครงสร้างสอบ ก.พ. 2570',
    ),
    'STRAT_TIMING_180': WebbookLink(
      url: '$baseUrl/books/reasoning/read/00-02-pacing-strategy-180m',
      label: 'สูตรบริหารเวลา 180 นาที',
    ),
    'STRAT_CHECKLIST': WebbookLink(
      url: '$baseUrl/books/reasoning/read/00-01-ocsc-2570-complete-handbook',
      label: 'คู่มือเตรียมสอบ e-Exam & Paper',
    ),
    'STRAT_ROI_PLAN': WebbookLink(
      url: '$baseUrl/books/reasoning/read/00-01-ocsc-2570-complete-handbook',
      label: 'แผนจัดลำดับอ่านให้คุ้มเวลา',
    ),
    'A1_GUIDE_SYM': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-04-symbolic-conditions',
      label: 'บทเรียน: เงื่อนไขสัญลักษณ์',
    ),
    'A1_GUIDE_SEQ': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-01-number-series-4-layers',
      label: 'บทเรียน: อนุกรม 4 ชั้น',
    ),
    'A1_GUIDE_THAI_LOGIC': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-07-thai-reading-ordering',
      label: 'บทเรียน: ภาษาไทย & ตรรกศาสตร์',
    ),
    'A1_GUIDE_MATH_LANG': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-02-basic-math-formulas',
      label: 'บทเรียน: คณิตพื้นฐาน',
    ),
    'A2_GUIDE_GRAMMAR': WebbookLink(
      url: '$baseUrl/books/english/read/02-03-english-grammar-core',
      label: 'บทเรียน: Grammar แกนหลัก',
    ),
    'A2_GUIDE_READING': WebbookLink(
      url: '$baseUrl/books/english/read/02-05-reading-comprehension-scan',
      label: 'บทเรียน: Reading Scan',
    ),
    'A3_GUIDE_DEADLINES': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-07-law-deadlines-master-table',
      label: 'ตารางตัวเลขระยะเวลากฎหมาย',
    ),
    'A3_GUIDE_ADMIN_GOOD': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-01-admin-organization-act',
      label: 'บทเรียน: ระเบียบบริหารฯ & บ้านเมืองที่ดี',
    ),
    'A3_GUIDE_TORT_ETHICS': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-04-official-liability-act',
      label: 'บทเรียน: ละเมิดเจ้าหน้าที่ & จริยธรรม',
    ),
  };

  static const Map<String, WebbookLink> _byCluster = {
    'A1.SEQ': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-01-number-series-4-layers',
      label: 'อ่านบท: อนุกรม 4 ชั้น',
    ),
    'A1.MATH': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-02-basic-math-formulas',
      label: 'อ่านบท: คณิตพื้นฐาน',
    ),
    'A1.DATA': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-03-data-tables-reading',
      label: 'อ่านบท: ตารางข้อมูล',
    ),
    'A1.SYM': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-04-symbolic-conditions',
      label: 'อ่านบท: เงื่อนไขสัญลักษณ์',
    ),
    'A1.VERB': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-05-verbal-conditions',
      label: 'อ่านบท: เงื่อนไขภาษา',
    ),
    'A1.LOGIC': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-06-logic-syllogisms',
      label: 'อ่านบท: ตรรกศาสตร์',
    ),
    'A1.THAI': WebbookLink(
      url: '$baseUrl/books/reasoning/read/01-07-thai-reading-ordering',
      label: 'อ่านบท: ภาษาไทย',
    ),
    'A2.CONV': WebbookLink(
      url: '$baseUrl/books/english/read/02-02-conversation-idioms',
      label: 'อ่านบท: Conversation',
    ),
    'A2.GRAM': WebbookLink(
      url: '$baseUrl/books/english/read/02-03-english-grammar-core',
      label: 'อ่านบท: Grammar แกนหลัก',
    ),
    'A2.VOCAB': WebbookLink(
      url: '$baseUrl/books/english/read/02-04-vocabulary-collocations',
      label: 'อ่านบท: Vocabulary',
    ),
    'A2.READ': WebbookLink(
      url: '$baseUrl/books/english/read/02-05-reading-comprehension-scan',
      label: 'อ่านบท: Reading Scan',
    ),
    'A3.ADMIN': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-01-admin-organization-act',
      label: 'อ่านบท: ระเบียบบริหารราชการฯ',
    ),
    'A3.GOOD': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-02-good-governance-decree',
      label: 'อ่านบท: กิจการบ้านเมืองที่ดี',
    ),
    'A3.PROC': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-03-admin-procedure-act',
      label: 'อ่านบท: วิ.ปกครอง',
    ),
    'A3.TORT': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-04-official-liability-act',
      label: 'อ่านบท: ละเมิดเจ้าหน้าที่',
    ),
    'A3.ETHICS': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-05-ethical-standards-act',
      label: 'อ่านบท: มาตรฐานจริยธรรม',
    ),
    'A3.CRIM': WebbookLink(
      url: '$baseUrl/books/public-law/read/03-06-criminal-code-offenses',
      label: 'อ่านบท: อาญา ม.157',
    ),
  };

  static const Map<String, WebbookLink> _byCategory = {
    'A1': WebbookLink(
      url: '$baseUrl/books/reasoning',
      label: 'เปิดตำรา: เล่ม 1 คิดวิเคราะห์',
    ),
    'A2': WebbookLink(
      url: '$baseUrl/books/english',
      label: 'เปิดตำรา: เล่ม 2 ภาษาอังกฤษ',
    ),
    'A3': WebbookLink(
      url: '$baseUrl/books/public-law',
      label: 'เปิดตำรา: เล่ม 3 กฎหมาย ก.พ.',
    ),
  };

  static WebbookLink forEncyclopedia(String id, {String? clusterId, String? categoryId}) =>
      _byEncyclopediaId[id] ??
      (clusterId != null ? _byCluster[clusterId] : null) ??
      (categoryId != null ? _byCategory[categoryId] : null) ??
      home;

  static WebbookLink forTopic({String? clusterId, String? categoryId}) =>
      (clusterId != null ? _byCluster[clusterId] : null) ??
      (categoryId != null ? _byCategory[categoryId] : null) ??
      home;

  static Future<void> open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
