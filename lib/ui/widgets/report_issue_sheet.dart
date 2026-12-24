import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../state/app_state.dart';

/// Opens a focused bottom sheet allowing any user (Guest or Signed-in)
/// to report question/key mistakes, outdated laws, bugs, or billing issues.
Future<void> showErrorReportSheet(
  BuildContext context,
  AppState state, {
  ErrorReportCategory initialCategory = ErrorReportCategory.questionError,
  String? itemId,
  String? itemLabel,
  String? screenContext,
}) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;

  var selectedCategory = initialCategory;
  final reasonCtrl = TextEditingController();
  final detailCtrl = TextEditingController();
  var busy = false;
  String? errorMsg;

  List<String> quickReasonsFor(ErrorReportCategory cat) => switch (cat) {
        ErrorReportCategory.questionError => const [
            'คำตอบเฉลยผิด',
            'โจทย์กำกวม / พิมพ์ตก',
            'สูตร / ตัวเลขแสดงผลผิด',
            'คำอธิบายไม่ตรงตัวเลือก',
          ],
        ErrorReportCategory.lawOutdated => const [
            'กฎหมายมีการแก้ไขล่าสุด',
            'เลขมาตรา / ระยะเวลาคลาดเคลื่อน',
            'คำศัพท์หรือนิยามไม่ครบ',
          ],
        ErrorReportCategory.appBug => const [
            'หน้าจอค้าง / กดไม่ไป',
            'เสียงหรือกราฟแสดงผลผิดปกติ',
            'ข้อมูลซิงก์ไม่ตรงกัน',
          ],
        ErrorReportCategory.paymentIssue => const [
            'ชำระเงินแล้วสิทธิ์ยังไม่เข้า',
            'กรอกโค้ดสิทธิ์ไม่ได้',
          ],
      };

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: k.surface,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final quickReasons = quickReasonsFor(selectedCategory);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 5,
                    decoration: BoxDecoration(
                      color: k.sunken,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('แจ้งข้อผิดพลาด / ปัญหาการใช้งาน', style: t.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'ข้อมูลจะถูกส่งตรงถึงทีมงานและบันทึกอ้างอิงอัตโนมัติ',
                  style: t.bodySmall?.copyWith(color: k.inkMuted),
                ),
                if (itemId != null || itemLabel != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: k.ground,
                      borderRadius: BorderRadius.circular(k.rMd),
                      border: Border.all(color: k.line),
                    ),
                    child: Text(
                      'อ้างอิง: ${itemLabel ?? itemId}${itemId != null ? " (ID: $itemId)" : ""}',
                      style: t.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text('ประเภทปัญหา', style: t.labelMedium),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cat in ErrorReportCategory.values)
                      ChoiceChip(
                        label: Text(cat.label),
                        selected: selectedCategory == cat,
                        onSelected: busy
                            ? null
                            : (_) => setModalState(() => selectedCategory = cat),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('เลือกหัวข้อด่วน หรือพิมพ์เอง', style: t.labelMedium),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final r in quickReasons)
                      ActionChip(
                        label: Text(r, style: const TextStyle(fontSize: 12)),
                        onPressed: busy
                            ? null
                            : () => setModalState(() {
                                  reasonCtrl.text = r;
                                  errorMsg = null;
                                }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  enabled: !busy,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: 'หัวข้อปัญหาที่พบ',
                    hintText: 'เช่น เฉลยข้อ ข. แต่วิธีทำตรงข้อ ค.',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(k.rMd),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: detailCtrl,
                  enabled: !busy,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: InputDecoration(
                    labelText: 'รายละเอียดเพิ่มเติม (ไม่บังคับ)',
                    hintText: 'ระบุจุดที่คลาดเคลื่อนหรือสิ่งที่อยากให้ทีมงานแก้ไข',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(k.rMd),
                    ),
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    errorMsg!,
                    style: TextStyle(color: k.miss, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final reason = reasonCtrl.text.trim();
                          if (reason.isEmpty) {
                            setModalState(() => errorMsg = 'กรุณาเลือกหรือกรอกหัวข้อปัญหาที่พบ');
                            return;
                          }
                          final messenger = ScaffoldMessenger.of(context);
                          setModalState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          try {
                            final id = await state.submitErrorReport(
                              category: selectedCategory,
                              reason: reason,
                              detail: detailCtrl.text,
                              itemId: itemId,
                              itemLabel: itemLabel,
                              screenContext: screenContext,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text('ส่งรายงานเรียบร้อยแล้ว (รหัส: $id) ขอบคุณที่ช่วยปรับปรุงคลังข้อสอบครับ'),
                              ),
                            );
                          } catch (e) {
                            if (!ctx.mounted) return;
                            setModalState(() {
                              busy = false;
                              errorMsg = e.toString();
                            });
                          }
                        },
                  child: Text(busy ? 'กำลังส่งรายงาน...' : 'ส่งรายงานถึงทีมงาน →'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
