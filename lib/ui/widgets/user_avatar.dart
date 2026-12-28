import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../../brand.dart';
import '../../state/app_state.dart';
import '../../state/sync_logic.dart';
import '../screens/profile_screen.dart';
import 'mascot_evolution_dialog.dart';

/// Displays the learner's uploaded custom photo when set, or falls back cleanly
/// to initials with optional edit camera indicator.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.state,
    this.radius = 22,
    this.showCameraBadge = false,
  });

  final AppState state;
  final double radius;
  final bool showCameraBadge;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    final t = Theme.of(context).textTheme;
    final bytes = state.avatarBytes;
    final diameter = radius * 2;

    final base = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: k.actionTint,
        border: Border.all(
          color: bytes != null ? k.stamp.withValues(alpha: 0.7) : k.action.withValues(alpha: 0.28),
          width: 1.6,
        ),
      ),
      child: ClipOval(
        child: bytes != null
            ? Image.memory(
                bytes,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            : Center(
                child: Text(
                  state.currentUser.initials,
                  style: (radius >= 26 ? t.titleLarge : t.titleSmall)?.copyWith(
                    color: k.action,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
      ),
    );

    if (!showCameraBadge) return base;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        base,
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            width: radius >= 26 ? 24 : 20,
            height: radius >= 26 ? 24 : 20,
            decoration: BoxDecoration(
              color: k.action,
              shape: BoxShape.circle,
              border: Border.all(color: k.surface, width: 1.8),
            ),
            child: Icon(
              Icons.photo_camera_rounded,
              size: radius >= 26 ? 13 : 11,
              color: k.onAction,
            ),
          ),
        ),
      ],
    );
  }
}

/// Dual companion avatar pairing the learner's profile photo with the evolving
/// Clay 3D Wichian Maat rank medallion on the Home screen.
class BuddyDualAvatar extends StatelessWidget {
  const BuddyDualAvatar({
    super.key,
    required this.state,
    required this.onTapUser,
    required this.onTapMascot,
  });

  final AppState state;
  final VoidCallback onTapUser;
  final VoidCallback onTapMascot;

  @override
  Widget build(BuildContext context) {
    final k = PrepTokens.of(context);
    return SizedBox(
      width: 68,
      height: 62,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 2,
            child: Tooltip(
              message: state.hasCustomAvatar ? 'เปลี่ยนรูปโปรไฟล์และชื่อ' : 'เพิ่มรูปโปรไฟล์ของคุณ',
              child: InkWell(
                onTap: onTapUser,
                borderRadius: BorderRadius.circular(999),
                child: UserAvatar(
                  state: state,
                  radius: 27,
                  showCameraBadge: !state.hasCustomAvatar,
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Tooltip(
              message: 'ดูคอลเลกชันน้องวิเชียร',
              child: InkWell(
                onTap: onTapMascot,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 30,
                  height: 30,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: k.surface,
                    border: Border.all(color: const Color(0xFFF59E0B), width: 1.8),
                    boxShadow: const [
                      BoxShadow(color: Color(0x220F172A), blurRadius: 6, offset: Offset(0, 2)),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      Brand.mascotForRank(state.masteryRank),
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Picks an image file/photo from device and saves it into [AppState] as compressed square PNG.
Future<bool> pickAndSaveProfilePhoto(
  BuildContext context,
  AppState state, {
  ImageSource source = ImageSource.gallery,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 90,
    );
    if (picked == null) return false;
    final bytes = await picked.readAsBytes();
    final ok = await state.updateProfilePhotoFromBytes(bytes);
    if (messenger != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ok ? 'อัปเดตรูปโปรไฟล์เรียบร้อยแล้ว' : 'ไม่สามารถอ่านไฟล์รูปภาพนี้ได้ กรุณาลองไฟล์ JPG หรือ PNG',
          ),
        ),
      );
    }
    return ok;
  } catch (_) {
    messenger?.showSnackBar(
      const SnackBar(content: Text('ไม่สามารถเข้าถึงคลังภาพได้ กรุณาลองใหม่อีกครั้ง')),
    );
    return false;
  }
}

/// Quick bottom sheet for updating custom profile photo & display name right from Home.
Future<void> showQuickProfileSheet(BuildContext context, AppState state) {
  final k = PrepTokens.of(context);
  final t = Theme.of(context).textTheme;
  final nameCtrl = TextEditingController(text: state.currentUser.displayName);
  final supportsCamera = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: k.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => AnimatedBuilder(
      animation: state,
      builder: (ctx, _) => Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              Row(
                children: [
                  UserAvatar(state: state, radius: 32, showCameraBadge: true),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('โปรไฟล์ & คู่หูของฉัน', style: t.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          'รูปและชื่อของคุณจะแสดงบนหน้าแรกและการ์ดแชร์ผลสอบ',
                          style: t.bodySmall?.copyWith(color: k.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Photo upload / remove actions
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => pickAndSaveProfilePhoto(ctx, state, source: ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: Text(state.hasCustomAvatar ? 'เปลี่ยนรูปจากเครื่อง' : 'อัปโหลดรูปโปรไฟล์'),
                  ),
                  if (supportsCamera)
                    OutlinedButton.icon(
                      onPressed: () => pickAndSaveProfilePhoto(ctx, state, source: ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded, size: 18),
                      label: const Text('ถ่ายรูป'),
                    ),
                  if (state.hasCustomAvatar)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await state.removeProfilePhoto();
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(content: Text('ลบรูปโปรไฟล์แล้ว')),
                          );
                        }
                      },
                      icon: Icon(Icons.delete_outline_rounded, size: 18, color: k.miss),
                      label: Text('ใช้ตัวอักษรย่อ', style: TextStyle(color: k.miss)),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Display Name quick edit
              TextField(
                controller: nameCtrl,
                maxLength: SyncLogic.maxDisplayNameLength,
                decoration: InputDecoration(
                  labelText: 'ชื่อเรียก / ชื่อที่แสดง',
                  helperText: 'ใช้เรียกชื่อบนหน้าแรกและการ์ดผลสอบ (1–${SyncLogic.maxDisplayNameLength} ตัวอักษร)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(k.rMd)),
                  suffixIcon: TextButton(
                    onPressed: () async {
                      final ok = await state.updateDisplayName(nameCtrl.text);
                      if (ok) {
                        nameCtrl.text = state.currentUser.displayName;
                      }
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'บันทึกชื่อ "${state.currentUser.displayName}" แล้ว'
                                  : 'กรุณากรอกชื่อ 1–${SyncLogic.maxDisplayNameLength} ตัวอักษร',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('บันทึก'),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        showMascotEvolutionDialog(context, state: state);
                      },
                      icon: const Icon(Icons.pets_rounded, size: 17),
                      label: const Text('ดูน้องวิเชียร', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => ProfileScreen(state: state)),
                        );
                      },
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('ตั้งค่าทั้งหมด', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
