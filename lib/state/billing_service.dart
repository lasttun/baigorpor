import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'admin_models.dart';
import 'entitlement.dart';

/// User-facing exception thrown by Cloud Function billing/claim actions.
class BillingException implements Exception {
  const BillingException(this.message, {this.code});
  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Server-backed billing & entitlement actions (Stripe Checkout, Pass Guarantee, Admin Inbox).
abstract class BillingService {
  Future<Uri> createStripeCheckout({
    required ExamPassTier tier,
    required Uri returnBaseUri,
  });

  Future<void> verifyAppleReceipt({
    required String productId,
    required String serverVerificationData,
    String? purchaseId,
    required bool isRestore,
  });

  Future<String> submitGuaranteeClaim({
    required String examSitting,
    required String proofNote,
  });

  Future<String> submitErrorReport(ErrorReportInput input);

  Future<bool> checkIsAdmin();

  Future<AdminDashboardSnapshot> fetchAdminDashboard();

  Future<AdminUserDetail> fetchAdminUserDetail(String targetUid);

  Future<void> resolveErrorReport({
    required String reportId,
    required String status,
    String adminNote = '',
  });

  Future<void> reviewGuaranteeClaim({
    required String targetUid,
    required String claimId,
    required String decision,
    String adminNote = '',
  });

  Future<void> setUserEntitlement({
    required String targetUid,
    required String tier,
    int? days,
    String note = '',
  });

  Future<void> setAdminRole({
    required String targetUid,
    required bool isAdmin,
  });
}

/// Default Cloud Functions (`asia-southeast1`) billing adapter.
class FirebaseBillingService implements BillingService {
  const FirebaseBillingService({this.region = 'asia-southeast1'});
  final String region;

  FirebaseFunctions _functions() {
    if (Firebase.apps.isEmpty) {
      throw const BillingException(
        'ยังไม่ได้เชื่อมต่อ Firebase สำหรับระบบชำระเงินและโค้ดสิทธิ์',
        code: 'firebase-uninitialized',
      );
    }
    return FirebaseFunctions.instanceFor(region: region);
  }

  BillingException _mapError(FirebaseFunctionsException e, String fallback) {
    final msg = (e.message?.trim().isNotEmpty ?? false) ? e.message!.trim() : fallback;
    return BillingException(msg, code: e.code);
  }

  @override
  Future<Uri> createStripeCheckout({
    required ExamPassTier tier,
    required Uri returnBaseUri,
  }) async {
    final cleanBase = returnBaseUri.replace(queryParameters: null, fragment: null);
    final successUrl = cleanBase.replace(queryParameters: {'payment': 'success'}).toString();
    final cancelUrl = cleanBase.replace(queryParameters: {'payment': 'cancel'}).toString();

    try {
      final callable = _functions().httpsCallable('createCheckoutSession');
      final res = await callable.call<Map<String, dynamic>>({
        'plan': tier.name,
        'successUrl': successUrl,
        'cancelUrl': cancelUrl,
      });
      final rawUrl = res.data['url']?.toString().trim() ?? '';
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
        throw const BillingException('ไม่ได้รับลิงก์ชำระเงินที่ถูกต้องจากเซิร์ฟเวอร์');
      }
      return uri;
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถสร้างหน้าชำระเงินได้ กรุณาลองใหม่');
    }
  }

  @override
  Future<String> submitGuaranteeClaim({
    required String examSitting,
    required String proofNote,
  }) async {
    try {
      final callable = _functions().httpsCallable('submitGuaranteeClaim');
      final res = await callable.call<Map<String, dynamic>>({
        'examSitting': examSitting.trim(),
        'proofNote': proofNote.trim(),
      });
      return res.data['claimId']?.toString() ?? 'submitted';
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถส่งคำขอรับประกันขยายเวลาได้');
    }
  }

  @override
  Future<String> submitErrorReport(ErrorReportInput input) async {
    try {
      final callable = _functions().httpsCallable('submitErrorReport');
      final res = await callable.call<Map<String, dynamic>>({
        'category': input.category.id,
        'reason': input.reason.trim(),
        'detail': input.detail.trim(),
        if (input.itemId != null && input.itemId!.isNotEmpty) 'itemId': input.itemId,
        if (input.itemLabel != null && input.itemLabel!.isNotEmpty) 'itemLabel': input.itemLabel,
        if (input.screenContext != null && input.screenContext!.isNotEmpty)
          'screenContext': input.screenContext,
        if (input.trackId != null && input.trackId!.isNotEmpty) 'trackId': input.trackId,
      });
      return res.data['reportId']?.toString() ?? 'reported';
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถส่งรายงานปัญหาได้ กรุณาลองใหม่');
    }
  }

  @override
  Future<bool> checkIsAdmin() async {
    if (Firebase.apps.isEmpty) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return false;
    try {
      final token = await user.getIdTokenResult();
      if (token.claims?['admin'] == true) return true;
      final adminDoc = await FirebaseFirestore.instance.doc('admins/${user.uid}').get();
      return adminDoc.exists && adminDoc.data()?['active'] != false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<AdminDashboardSnapshot> fetchAdminDashboard() async {
    try {
      final callable = _functions().httpsCallable('adminGetDashboard');
      final res = await callable.call<Map<String, dynamic>>();
      return AdminDashboardSnapshot.fromJson(res.data);
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถโหลดข้อมูลศูนย์ผู้ดูแลระบบได้');
    }
  }

  @override
  Future<AdminUserDetail> fetchAdminUserDetail(String targetUid) async {
    try {
      final callable = _functions().httpsCallable('adminGetUserDetail');
      final res = await callable.call<Map<String, dynamic>>({'targetUid': targetUid});
      return AdminUserDetail.fromJson(res.data);
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถโหลดประวัติการสอบของผู้ใช้นี้ได้');
    }
  }

  @override
  Future<void> resolveErrorReport({
    required String reportId,
    required String status,
    String adminNote = '',
  }) async {
    try {
      final callable = _functions().httpsCallable('adminResolveErrorReport');
      await callable.call<Map<String, dynamic>>({
        'reportId': reportId,
        'status': status,
        'adminNote': adminNote.trim(),
      });
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถอัปเดตสถานะรายงานปัญหาได้');
    }
  }

  @override
  Future<void> reviewGuaranteeClaim({
    required String targetUid,
    required String claimId,
    required String decision,
    String adminNote = '',
  }) async {
    try {
      final callable = _functions().httpsCallable('adminReviewGuaranteeClaim');
      await callable.call<Map<String, dynamic>>({
        'targetUid': targetUid,
        'claimId': claimId,
        'decision': decision,
        'adminNote': adminNote.trim(),
      });
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถพิจารณาคำขอรับประกันได้');
    }
  }

  @override
  Future<void> setUserEntitlement({
    required String targetUid,
    required String tier,
    int? days,
    String note = '',
  }) async {
    try {
      final callable = _functions().httpsCallable('adminSetUserEntitlement');
      await callable.call<Map<String, dynamic>>({
        'targetUid': targetUid,
        'tier': tier,
        if (days != null) 'days': days,
        'note': note.trim(),
      });
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถอัปเดตสิทธิ์ผู้ใช้ได้');
    }
  }

  @override
  Future<void> setAdminRole({
    required String targetUid,
    required bool isAdmin,
  }) async {
    try {
      final callable = _functions().httpsCallable('adminSetAdminRole');
      await callable.call<Map<String, dynamic>>({
        'targetUid': targetUid,
        'isAdmin': isAdmin,
      });
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถอัปเดตสิทธิ์ผู้ดูแลระบบได้');
    }
  }

  @override
  Future<void> verifyAppleReceipt({
    required String productId,
    required String serverVerificationData,
    String? purchaseId,
    required bool isRestore,
  }) async {
    try {
      final callable = _functions().httpsCallable('verifyAppleReceipt');
      await callable.call<Map<String, dynamic>>({
        'productId': productId,
        'serverVerificationData': serverVerificationData,
        if (purchaseId != null && purchaseId.isNotEmpty) 'purchaseId': purchaseId,
        'isRestore': isRestore,
      });
    } on FirebaseFunctionsException catch (e) {
      throw _mapError(e, 'ไม่สามารถตรวจสอบใบเสร็จ App Store ได้ กรุณาลองใหม่');
    }
  }
}
