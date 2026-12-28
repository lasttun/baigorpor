import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';

/// Displays easy-to-understand PDPA Privacy Policy & Terms of Service in plain Thai.
Future<void> showLegalSheet(BuildContext context, {bool initialTerms = false}) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  var showTerms = initialTerms;

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.9,
        builder: (_, sc) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 5,
                  decoration: BoxDecoration(color: k.sunken, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Text('ความเป็นส่วนตัวและข้อตกลง (PDPA)', style: t.titleLarge),
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('นโยบายความเป็นส่วนตัว')),
                  ButtonSegment(value: true, label: Text('ข้อตกลงการใช้งาน')),
                ],
                selected: {showTerms},
                onSelectionChanged: (v) => setModalState(() => showTerms = v.first),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  controller: sc,
                  child: showTerms
                      ? const _LegalSectionList(
                          items: [
                            (
                              '1. ขอบเขตบริการ',
                              '${Brand.disclaimer} เนื้อหาและแนวข้อสอบจัดทำขึ้นเพื่อช่วยฝึกฝนและประเมินความพร้อมก่อนสอบเท่านั้น',
                            ),
                            (
                              '2. การใช้งานเนื้อหาอย่างถูกต้อง',
                              'คลังข้อสอบ คำอธิบาย และหลักจำภายในแอปสงวนไว้สำหรับการเตรียมสอบส่วนบุคคล ห้ามคัดลอกหรือนำไปจำหน่ายต่อ',
                            ),
                            (
                              '3. สิทธิ์แพ็กเกจและการคืนเงิน',
                              'หากสั่งซื้อแพ็กเกจ สามารถขอคืนเงินได้ภายใน ${Brand.refundDays} วันตามเงื่อนไข โดยติดต่อทีมงานที่ ${Brand.supportEmail}',
                            ),
                            (
                              '4. การลบบัญชี',
                              'คุณสามารถลบบัญชีและข้อมูลทั้งหมดได้เองทุกเวลาในหน้าโปรไฟล์',
                            ),
                          ],
                        )
                      : const _LegalSectionList(
                          items: [
                            (
                              '1. เราเก็บข้อมูลอะไรบ้าง?',
                              'เราเก็บเฉพาะชื่อที่แสดง อีเมล ประวัติการทำข้อสอบ ข้อที่เคยพลาด และความคืบหน้าในการทบทวน เพื่อให้คุณกลับมาฝึกต่อได้ทุกเครื่องโดยสถิติไม่หาย',
                            ),
                            (
                              '2. ใครเห็นข้อมูลของคุณได้บ้าง?',
                              'ข้อมูลการทำข้อสอบและสถิติทั้งหมดเป็นส่วนตัว เห็นได้เฉพาะบัญชีของคุณคนเดียว ไม่มีการนำไปขาย แชร์ หรือเปิดเผยให้บุคคลภายนอก',
                            ),
                            (
                              '3. สิทธิของคุณตามกฎหมาย PDPA',
                              'คุณสามารถแก้ไขชื่อโปรไฟล์ ออกจากระบบ หรือสั่งลบบัญชีพร้อมประวัติการทำข้อสอบทั้งหมดออกจากระบบอย่างถาวรได้ทันทีในหน้าโปรไฟล์',
                            ),
                            (
                              '4. ช่องทางติดต่อทีมงาน',
                              'หากมีคำถามเกี่ยวกับข้อมูลส่วนตัว ติดต่อได้ที่ ${Brand.supportEmail}',
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('รับทราบ'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LegalSectionList extends StatelessWidget {
  const _LegalSectionList({required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (title, body) in items) ...[
          Text(title, style: t.titleSmall),
          const SizedBox(height: 4),
          Text(body, style: t.bodyMedium),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
