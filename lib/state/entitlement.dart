import '../brand.dart';
import 'user_account.dart';

/// Server-authoritative One-Time Pass tiers read from `users/{uid}/billing/entitlement`.
/// Designed for non-renewing time-based access (Stripe one-time / iOS Non-Renewing Subscription).
enum ExamPassTier {
  free('ฟรี', 0),
  sprint30('Sprint Pass 30 วัน', 30),
  season180('Season Pass 180 วัน', 180),
  annual365('Annual Pass 365 วัน', 365),
  voucher('Partner / Voucher Pass', 180);

  const ExamPassTier(this.label, this.defaultDays);
  final String label;
  final int defaultDays;

  bool get isPaidTier => this != ExamPassTier.free;
}

/// Progress toward Pass-or-Extend Guarantee qualification (Annual 365 Pass only).
class PassGuaranteeStatus {
  const PassGuaranteeStatus({
    required this.eligibleTier,
    required this.extensionsUsed,
    required this.attemptsDone,
    required this.mocksDone,
  });

  final bool eligibleTier;
  final int extensionsUsed;
  final int attemptsDone;
  final int mocksDone;

  bool get hasUsedExtension => extensionsUsed >= 1;
  bool get metAttempts => attemptsDone >= Brand.guaranteeMinAttempts;
  bool get metMocks => mocksDone >= Brand.guaranteeMinMocks;
  bool get isQualified => eligibleTier && !hasUsedExtension && metAttempts && metMocks;

  double get overallProgress {
    final a = (attemptsDone / Brand.guaranteeMinAttempts).clamp(0.0, 1.0);
    final m = (mocksDone / Brand.guaranteeMinMocks).clamp(0.0, 1.0);
    return (a * 0.7) + (m * 0.3);
  }
}

class ExamPassEntitlement {
  const ExamPassEntitlement({
    this.tier = ExamPassTier.free,
    this.active = false,
    this.expiresAt,
    this.source = 'none',
    this.updatedAt,
    this.guaranteeEligible = false,
    this.guaranteeExtensionsUsed = 0,
    this.maxDevices = Brand.maxDevicesPerPass,
  });

  final ExamPassTier tier;
  final bool active;
  final DateTime? expiresAt;
  final String source; // 'none', 'stripe_promptpay', 'stripe_card', 'apple_iap', 'google_play', 'voucher', 'admin'
  final DateTime? updatedAt;
  final bool guaranteeEligible;
  final int guaranteeExtensionsUsed;
  final int maxDevices;

  bool isUnlockedAt([DateTime? now]) {
    if (!active || tier == ExamPassTier.free) return false;
    final ref = now ?? DateTime.now();
    return expiresAt == null || expiresAt!.isAfter(ref);
  }

  int daysRemaining([DateTime? now]) {
    if (!isUnlockedAt(now) || expiresAt == null) return 0;
    final diff = expiresAt!.difference(now ?? DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Enforces account linking before checkout so non-renewing passes are never lost on a guest device.
  static bool canPurchasePass(UserAccount account) => !account.isGuest;

  PassGuaranteeStatus guaranteeStatus({
    required int attemptsDone,
    required int mocksDone,
  }) =>
      PassGuaranteeStatus(
        eligibleTier: tier == ExamPassTier.annual365 && guaranteeEligible,
        extensionsUsed: guaranteeExtensionsUsed,
        attemptsDone: attemptsDone,
        mocksDone: mocksDone,
      );

  Map<String, dynamic> toJson() => {
        'tier': tier.name,
        'active': active,
        if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
        'source': source,
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
        'guaranteeEligible': guaranteeEligible,
        'guaranteeExtensionsUsed': guaranteeExtensionsUsed,
        'maxDevices': maxDevices,
      };

  static ExamPassEntitlement fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const ExamPassEntitlement();
    final rawTier = json['tier'] as String? ?? 'free';
    final tier = switch (rawTier) {
      'monthly' => ExamPassTier.sprint30,
      'examPass' => ExamPassTier.annual365,
      _ => ExamPassTier.values.firstWhere(
          (e) => e.name == rawTier,
          orElse: () => ExamPassTier.free,
        ),
    };
    return ExamPassEntitlement(
      tier: tier,
      active: json['active'] as bool? ?? false,
      expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? ''),
      source: json['source'] as String? ?? 'none',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      guaranteeEligible: (json['guaranteeEligible'] as bool?) ?? (tier == ExamPassTier.annual365),
      guaranteeExtensionsUsed: (json['guaranteeExtensionsUsed'] as num?)?.toInt() ?? 0,
      maxDevices: (json['maxDevices'] as num?)?.toInt() ?? Brand.maxDevicesPerPass,
    );
  }
}
