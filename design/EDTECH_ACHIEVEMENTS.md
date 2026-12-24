# Baigorpor (`ใบ ก.พ.`) — Steam-Style EdTech Achievements Spec

ระบบตราความสำเร็จ **12 เหรียญ (4 หมวด × 3 เควส)** ที่ผสานแรงจูงใจแบบ **Steam Achievements** เข้ากับหลัก **เทคโนโลยีการศึกษา (Learning Science / EdTech)** เพื่อส่งเสริมพฤติกรรมการเรียนรู้ที่ได้ผลจริง แทนการเก็บแต้มแบบท่องจำ

---

## 1. โครงสร้าง 4 หมวดหลัก (4 Learning Science Pillars × 3 Quests)

| หมวด | ID | ชื่อตรา | หลักการ EdTech (`tag`) | เงื่อนไขการปลดล็อก (เชื่อมกับ `prepkit`) | Rarity อ้างอิง |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1. รู้ตัว & มั่นใจ** (`meta`) | `meta_baseline` | รู้ระดับตัวเอง | `Baseline Assessment` | ทำชุด Diagnostic หรือ Drill จบชุดแรก | 71.0% |
| | `meta_calibrated` | รู้จริงไม่เดาสุ่ม | `Confidence Calibration` | ตอบถูกพร้อมเลือก `Confidence.sure` ต่อเนื่อง 5 ข้อ | 18.4% |
| | `meta_hyper` | นักล่าจุดพลาด | `Hypercorrection Effect` | แก้โจทย์ที่เคย "มั่นใจแต่ผิด" จนตอบถูกในรอบทบทวน | 11.6% |
| **2. ทวนซ้ำ SM-2** (`srs`) | `srs_recall` | ดึงความจำครั้งแรก | `Retrieval Practice` | ทบทวนคิว SRS / Flashcard อย่างน้อย 1 ข้อ | 49.2% |
| | `srs_spacing` | ทวนซ้ำตามจังหวะสมอง | `SM-2 Spacing Effect` | เคลียร์คิว SM-2 สะสมครบ 5 ข้อ | 16.8% |
| | `srs_interleave` | ฝึกสลับหมวด | `Interleaved Practice` | ฝึกทำข้อสอบครอบคลุมทั้ง 3 กลุ่มวิชา (`A1`, `E1`, `L1`) | 13.5% |
| **3. เชี่ยวชาญรายบท** (`mastery`) | `mast_law` | อ้างอิงตัวบทกฎหมาย | `Elaborative Interrogation` | กดเปิดอ่าน `ตัวบทกฎหมาย` หรือ `เหตุผลตัวลวง` ครบ 5 ครั้ง | 8.9% |
| | `mast_gate` | ผ่านเกณฑ์ระดับชั้น | `Mastery Threshold` | ทำคะแนนผ่านเกณฑ์ ป.ตรี (60/50/60) หรือ ป.โท (65/50/60) | 22.1% |
| | `mast_remediate` | ปิดจุดบอดถาวร | `Targeted Remediation` | ฝึกซ่อมหมวดที่อ่อนที่สุด (`Weakest Cluster`) ครบ 5 ข้อ | 7.4% |
| **4. คุมเวลา & สอบจริง** (`pacing`) | `pace_fluency` | คุมจังหวะไร้ Time-Trap | `Cognitive Fluency` | ทำข้อสอบ 10 ข้อขึ้นไปโดยไม่มีข้อใดติดหล่มเกินเกณฑ์เวลา | 9.4% |
| | `pace_eexam` | พิชิตสนาม e-Exam | `Near-Transfer Simulation` | สอบจำลอง `SessionMode.exam` ผ่านครบทุกหมวดในครั้งเดียว | 12.4% |
| | `pace_platinum` | ใบ ก.พ. 100% (Platinum) | `Full Learning Mastery` | ปลดล็อกตราหลักการเรียนรู้ครบทั้ง 11 เควสก่อนหน้า | 1.3% |

---

## 2. กติกา UX & Visual (Steam-Style Standard)

1. **Unlocked vs Locked State**:
   - **Unlocked**: แสดงไอคอนสีสด (Bold Geometric Flat), ป้ายหลักการ EdTech, แถบความคืบหน้าเต็ม (`max/max`), และป้าย `ปลดล็อกแล้ว`
   - **Locked**: แสดงไอคอนโทนเทา (`opacity` ต่ำ + แม่กุญแจ `🔒`), แถบความคืบหน้าปัจจุบัน (`cur/max`), และป้าย `% ของผู้สอบ` (Rarity)
2. **Steam-Style Achievement Toast Pop-up**:
   - พื้นหลัง Slate เข้ม (`#1E293B`), ขอบเรืองแสงทอง-มรกต (`#F59E0B` / `#10B981`)
   - แสดงคิว Pop-up อัตโนมัติทันทีเมื่อปลดล็อกตราใหม่หลัง `recordAttempt()`, `recordLawConsult()`, `recordSrsReview()`, หรือ `finishExamSession()`
   - แตะที่ Pop-up เพื่อนำทางไปแท็บ **ความก้าวหน้า** (`tab = 3`) ได้ทันที
