/// Category choices for user-submitted question / law / app issue reports.
enum ErrorReportCategory {
  questionError('question_error', 'ข้อสอบ / เฉลยผิด'),
  lawOutdated('law_outdated', 'กฎหมาย / เนื้อหาอัปเดต'),
  appBug('app_bug', 'บั๊ก / หน้าจอค้าง'),
  paymentIssue('payment_issue', 'ปัญหาชำระเงิน / แพ็กเกจ');

  const ErrorReportCategory(this.id, this.label);
  final String id;
  final String label;

  static ErrorReportCategory fromId(String raw) => ErrorReportCategory.values.firstWhere(
        (e) => e.id == raw,
        orElse: () => ErrorReportCategory.appBug,
      );
}

class ErrorReportInput {
  const ErrorReportInput({
    required this.category,
    required this.reason,
    this.detail = '',
    this.itemId,
    this.itemLabel,
    this.screenContext,
    this.trackId,
  });

  final ErrorReportCategory category;
  final String reason;
  final String detail;
  final String? itemId;
  final String? itemLabel;
  final String? screenContext;
  final String? trackId;
}

class AdminErrorReport {
  const AdminErrorReport({
    required this.id,
    required this.uid,
    required this.userEmail,
    required this.displayName,
    required this.category,
    required this.reason,
    required this.detail,
    this.itemId,
    this.itemLabel,
    this.screenContext,
    required this.status,
    required this.adminNote,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String uid;
  final String userEmail;
  final String displayName;
  final ErrorReportCategory category;
  final String reason;
  final String detail;
  final String? itemId;
  final String? itemLabel;
  final String? screenContext;
  final String status; // open, in_review, resolved, dismissed
  final String adminNote;
  final String createdAt;
  final String updatedAt;

  bool get isResolved => status == 'resolved' || status == 'dismissed';

  factory AdminErrorReport.fromJson(Map<String, dynamic> j) => AdminErrorReport(
        id: j['id']?.toString() ?? '',
        uid: j['uid']?.toString() ?? '',
        userEmail: j['userEmail']?.toString() ?? '',
        displayName: j['displayName']?.toString() ?? '',
        category: ErrorReportCategory.fromId(j['category']?.toString() ?? ''),
        reason: j['reason']?.toString() ?? '',
        detail: j['detail']?.toString() ?? '',
        itemId: j['itemId']?.toString(),
        itemLabel: j['itemLabel']?.toString(),
        screenContext: j['screenContext']?.toString(),
        status: j['status']?.toString() ?? 'open',
        adminNote: j['adminNote']?.toString() ?? '',
        createdAt: j['createdAt']?.toString() ?? '',
        updatedAt: j['updatedAt']?.toString() ?? '',
      );
}

class AdminGuaranteeClaim {
  const AdminGuaranteeClaim({
    required this.claimId,
    required this.targetUid,
    required this.status,
    required this.attemptsAtClaim,
    required this.mocksAtClaim,
    required this.examSitting,
    required this.proofNote,
    required this.adminNote,
    required this.createdAt,
    this.reviewedAt,
  });

  final String claimId;
  final String targetUid;
  final String status; // pending_review, approved, rejected
  final int attemptsAtClaim;
  final int mocksAtClaim;
  final String examSitting;
  final String proofNote;
  final String adminNote;
  final String createdAt;
  final String? reviewedAt;

  bool get isPending => status == 'pending_review';

  factory AdminGuaranteeClaim.fromJson(Map<String, dynamic> j) => AdminGuaranteeClaim(
        claimId: j['claimId']?.toString() ?? '',
        targetUid: j['targetUid']?.toString() ?? '',
        status: j['status']?.toString() ?? 'pending_review',
        attemptsAtClaim: (j['attemptsAtClaim'] as num?)?.toInt() ?? 0,
        mocksAtClaim: (j['mocksAtClaim'] as num?)?.toInt() ?? 0,
        examSitting: j['examSitting']?.toString() ?? '',
        proofNote: j['proofNote']?.toString() ?? '',
        adminNote: j['adminNote']?.toString() ?? '',
        createdAt: j['createdAt']?.toString() ?? '',
        reviewedAt: j['reviewedAt']?.toString(),
      );
}

class AdminSystemLog {
  const AdminSystemLog({
    required this.id,
    required this.channel,
    required this.event,
    this.uid,
    this.plan,
    this.source,
    this.amountTotal,
    required this.createdAt,
  });

  final String id;
  final String channel;
  final String event;
  final String? uid;
  final String? plan;
  final String? source;
  final int? amountTotal;
  final String createdAt;

  factory AdminSystemLog.fromJson(Map<String, dynamic> j) => AdminSystemLog(
        id: j['id']?.toString() ?? '',
        channel: j['channel']?.toString() ?? '',
        event: j['event']?.toString() ?? '',
        uid: j['uid']?.toString(),
        plan: j['plan']?.toString(),
        source: j['source']?.toString(),
        amountTotal: (j['amountTotal'] as num?)?.toInt(),
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class AdminOverviewStats {
  const AdminOverviewStats({
    this.totalUsers = 0,
    this.registeredUsers = 0,
    this.guestUsers = 0,
    this.paidUsers = 0,
    this.adminUsers = 0,
    this.openReportsCount = 0,
    this.pendingClaimsCount = 0,
    this.totalRevenueThb = 0,
    this.paymentEventCount = 0,
  });

  final int totalUsers;
  final int registeredUsers;
  final int guestUsers;
  final int paidUsers;
  final int adminUsers;
  final int openReportsCount;
  final int pendingClaimsCount;
  final int totalRevenueThb;
  final int paymentEventCount;

  factory AdminOverviewStats.fromJson(Map<String, dynamic> j) => AdminOverviewStats(
        totalUsers: (j['totalUsers'] as num?)?.toInt() ?? 0,
        registeredUsers: (j['registeredUsers'] as num?)?.toInt() ?? 0,
        guestUsers: (j['guestUsers'] as num?)?.toInt() ?? 0,
        paidUsers: (j['paidUsers'] as num?)?.toInt() ?? 0,
        adminUsers: (j['adminUsers'] as num?)?.toInt() ?? 0,
        openReportsCount: (j['openReportsCount'] as num?)?.toInt() ?? 0,
        pendingClaimsCount: (j['pendingClaimsCount'] as num?)?.toInt() ?? 0,
        totalRevenueThb: (j['totalRevenueThb'] as num?)?.toInt() ?? 0,
        paymentEventCount: (j['paymentEventCount'] as num?)?.toInt() ?? 0,
      );
}

class AdminUserRecord {
  const AdminUserRecord({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.isAnonymous,
    required this.isAdmin,
    this.adminRole = '',
    this.tier = 'free',
    this.entitlementActive = false,
    this.expiresAt,
    this.source,
    this.createdAt = '',
    this.lastSignInAt = '',
  });

  final String uid;
  final String email;
  final String displayName;
  final bool isAnonymous;
  final bool isAdmin;
  final String adminRole;
  final String tier;
  final bool entitlementActive;
  final String? expiresAt;
  final String? source;
  final String createdAt;
  final String lastSignInAt;

  String get displayLabel {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (email.trim().isNotEmpty) return email.trim();
    return isAnonymous ? 'Guest (${uid.length > 6 ? uid.substring(0, 6) : uid})' : uid;
  }

  String get tierLabel {
    if (!entitlementActive || tier == 'free') return 'Free';
    return switch (tier) {
      'annual365' => 'Annual 365',
      'season180' => 'Season 180',
      'sprint30' => 'Sprint 30',
      _ => tier,
    };
  }

  factory AdminUserRecord.fromJson(Map<String, dynamic> j) => AdminUserRecord(
        uid: j['uid']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        displayName: j['displayName']?.toString() ?? '',
        isAnonymous: j['isAnonymous'] == true,
        isAdmin: j['isAdmin'] == true,
        adminRole: j['adminRole']?.toString() ?? '',
        tier: j['tier']?.toString() ?? 'free',
        entitlementActive: j['entitlementActive'] == true,
        expiresAt: j['expiresAt']?.toString(),
        source: j['source']?.toString(),
        createdAt: j['createdAt']?.toString() ?? '',
        lastSignInAt: j['lastSignInAt']?.toString() ?? '',
      );
}

class AdminUserExamResult {
  const AdminUserExamResult({
    required this.id,
    required this.title,
    required this.correct,
    required this.total,
    required this.answered,
    required this.byCategory,
    required this.finishedAt,
    required this.elapsedSeconds,
    this.slow,
    this.slowRight,
    this.lookups,
    this.lookedUp,
    this.limitSeconds,
  });

  final String id;
  final String title;
  final int correct;
  final int total;
  final int answered;
  final Map<String, (int correct, int total)> byCategory;
  final String finishedAt;
  final int elapsedSeconds;
  final int? slow;
  final int? slowRight;
  final int? lookups;
  final int? lookedUp;
  final int? limitSeconds;

  bool get isDiagnostic => id.startsWith('diag:');
  int get percent => total <= 0 ? 0 : ((correct / total) * 100).round();
  double? get avgSecondsPerAnswered {
    if (elapsedSeconds <= 0) return null;
    final denom = answered > 0 ? answered : total;
    return denom > 0 ? elapsedSeconds / denom : null;
  }

  String? get pacingPatternLabel {
    if (total <= 0) return null;
    final unanswered = total - answered;
    if (limitSeconds != null && unanswered >= 3 && elapsedSeconds >= limitSeconds! - 60) {
      return 'ทำไม่ทันเวลา';
    }
    if (slow != null && slowRight != null && answered >= total / 2) {
      if (slow! >= (total * 0.2).ceil() && slowRight! >= (slow! * 0.7).ceil()) {
        return 'ช้าแต่แม่น (>90วิ)';
      }
    }
    if (limitSeconds != null && elapsedSeconds < limitSeconds! * 0.55 && percent < 60) {
      return 'รีบทำ / พลาดไว';
    }
    if (answered >= total / 2) return 'จังหวะสม่ำเสมอ';
    return null;
  }

  bool passedAllGates(String trackId) {
    if (byCategory.isEmpty) return false;
    final gates = trackId == 'master'
        ? const {'A1': 0.65, 'A2': 0.50, 'A3': 0.60}
        : const {'A1': 0.60, 'A2': 0.50, 'A3': 0.60};
    for (final entry in byCategory.entries) {
      final threshold = gates[entry.key];
      if (threshold == null || entry.value.$2 <= 0) continue;
      if ((entry.value.$1 / entry.value.$2) < threshold) return false;
    }
    return true;
  }

  factory AdminUserExamResult.fromJson(Map<String, dynamic> j) {
    final rawCat = j['byCategory'];
    final byCat = <String, (int, int)>{};
    if (rawCat is Map) {
      for (final e in rawCat.entries) {
        if (e.value is List && (e.value as List).length >= 2) {
          final l = e.value as List;
          byCat[e.key.toString()] = ((l[0] as num?)?.toInt() ?? 0, (l[1] as num?)?.toInt() ?? 0);
        }
      }
    }
    return AdminUserExamResult(
      id: j['id']?.toString() ?? '',
      title: j['title']?.toString() ?? '',
      correct: (j['correct'] as num?)?.toInt() ?? 0,
      total: (j['total'] as num?)?.toInt() ?? 0,
      answered: (j['answered'] as num?)?.toInt() ?? 0,
      byCategory: byCat,
      finishedAt: j['finishedAt']?.toString() ?? '',
      elapsedSeconds: (j['elapsedSeconds'] as num?)?.toInt() ?? 0,
      slow: (j['slow'] as num?)?.toInt(),
      slowRight: (j['slowRight'] as num?)?.toInt(),
      lookups: (j['lookups'] as num?)?.toInt(),
      lookedUp: (j['lookedUp'] as num?)?.toInt(),
      limitSeconds: (j['limitSeconds'] as num?)?.toInt(),
    );
  }
}

class AdminUserAttempt {
  const AdminUserAttempt({
    required this.itemId,
    required this.letter,
    required this.correct,
    required this.at,
    required this.mode,
    this.confidence,
    this.seconds,
  });

  final String itemId;
  final String letter;
  final bool correct;
  final String at;
  final String mode;
  final String? confidence;
  final int? seconds;

  factory AdminUserAttempt.fromJson(Map<String, dynamic> j) => AdminUserAttempt(
        itemId: j['itemId']?.toString() ?? '',
        letter: j['letter']?.toString() ?? '',
        correct: j['correct'] == true,
        at: j['at']?.toString() ?? '',
        mode: j['mode']?.toString() ?? 'drill',
        confidence: j['confidence']?.toString(),
        seconds: (j['seconds'] as num?)?.toInt(),
      );
}

class AdminCompactAttempt {
  const AdminCompactAttempt({
    required this.itemId,
    required this.correct,
    this.seconds,
  });

  final String itemId;
  final bool correct;
  final int? seconds;

  factory AdminCompactAttempt.fromJson(Map<String, dynamic> j) => AdminCompactAttempt(
        itemId: j['i']?.toString() ?? '',
        correct: j['c'] == true,
        seconds: (j['s'] as num?)?.toInt(),
      );
}

class AdminUserPrefs {
  const AdminUserPrefs({
    this.track = 'bachelor',
    this.role = '',
    this.targetDays = 0,
    this.targetExamDate,
    this.dailyGoal = 0,
    this.drillCount = 0,
    this.srsReviews = 0,
    this.lawConsults = 0,
    this.bestStreak = 0,
    this.lastSrsDate,
  });

  final String track;
  final String role;
  final int targetDays;
  final String? targetExamDate;
  final int dailyGoal;
  final int drillCount;
  final int srsReviews;
  final int lawConsults;
  final int bestStreak;
  final String? lastSrsDate;

  factory AdminUserPrefs.fromJson(Map<String, dynamic> j) => AdminUserPrefs(
        track: j['track']?.toString() ?? 'bachelor',
        role: j['role']?.toString() ?? '',
        targetDays: (j['targetDays'] as num?)?.toInt() ?? 0,
        targetExamDate: j['targetExamDate']?.toString(),
        dailyGoal: (j['dailyGoal'] as num?)?.toInt() ?? 0,
        drillCount: (j['drillCount'] as num?)?.toInt() ?? 0,
        srsReviews: (j['srsReviews'] as num?)?.toInt() ?? 0,
        lawConsults: (j['lawConsults'] as num?)?.toInt() ?? 0,
        bestStreak: (j['bestStreak'] as num?)?.toInt() ?? 0,
        lastSrsDate: j['lastSrsDate']?.toString(),
      );
}

class AdminUserSummary {
  const AdminUserSummary({
    this.totalAttempts = 0,
    this.correctAttempts = 0,
    this.drillAttempts = 0,
    this.examAttempts = 0,
    this.totalSeconds = 0,
    this.timedCount = 0,
    this.guessCount = 0,
    this.unsureCount = 0,
    this.sureCount = 0,
    this.hypercorrectionCount = 0,
    this.luckyGuessCount = 0,
    this.unlockedBadges = 0,
    this.srsCardsStarted = 0,
    this.srsCardsRecalled = 0,
    this.webbookCompletedSlugs = const [],
  });

  final int totalAttempts;
  final int correctAttempts;
  final int drillAttempts;
  final int examAttempts;
  final int totalSeconds;
  final int timedCount;
  final int guessCount;
  final int unsureCount;
  final int sureCount;
  final int hypercorrectionCount;
  final int luckyGuessCount;
  final int unlockedBadges;
  final int srsCardsStarted;
  final int srsCardsRecalled;
  final List<String> webbookCompletedSlugs;

  int get accuracyPct => totalAttempts <= 0 ? 0 : ((correctAttempts / totalAttempts) * 100).round();
  double get avgSeconds => timedCount <= 0 ? 0 : totalSeconds / timedCount;

  factory AdminUserSummary.fromJson(Map<String, dynamic> j) => AdminUserSummary(
        totalAttempts: (j['totalAttempts'] as num?)?.toInt() ?? 0,
        correctAttempts: (j['correctAttempts'] as num?)?.toInt() ?? 0,
        drillAttempts: (j['drillAttempts'] as num?)?.toInt() ?? 0,
        examAttempts: (j['examAttempts'] as num?)?.toInt() ?? 0,
        totalSeconds: (j['totalSeconds'] as num?)?.toInt() ?? 0,
        timedCount: (j['timedCount'] as num?)?.toInt() ?? 0,
        guessCount: (j['guessCount'] as num?)?.toInt() ?? 0,
        unsureCount: (j['unsureCount'] as num?)?.toInt() ?? 0,
        sureCount: (j['sureCount'] as num?)?.toInt() ?? 0,
        hypercorrectionCount: (j['hypercorrectionCount'] as num?)?.toInt() ?? 0,
        luckyGuessCount: (j['luckyGuessCount'] as num?)?.toInt() ?? 0,
        unlockedBadges: (j['unlockedBadges'] as num?)?.toInt() ?? 0,
        srsCardsStarted: (j['srsCardsStarted'] as num?)?.toInt() ?? 0,
        srsCardsRecalled: (j['srsCardsRecalled'] as num?)?.toInt() ?? 0,
        webbookCompletedSlugs: (j['webbookCompletedSlugs'] is List)
            ? (j['webbookCompletedSlugs'] as List).map((e) => e.toString()).toList(growable: false)
            : const [],
      );
}

class AdminBehaviorEvent {
  const AdminBehaviorEvent({
    required this.event,
    required this.at,
    this.params = const {},
  });

  final String event;
  final String at;
  final Map<String, dynamic> params;

  factory AdminBehaviorEvent.fromJson(Map<String, dynamic> j) => AdminBehaviorEvent(
        event: j['event']?.toString() ?? '',
        at: j['at']?.toString() ?? '',
        params: j['params'] is Map ? Map<String, dynamic>.from(j['params'] as Map) : const {},
      );
}

class AdminUserBehavior {
  const AdminUserBehavior({
    this.firstSeenAt = '',
    this.lastEventAt = '',
    this.eventCounts = const {},
    this.recentEvents = const [],
    this.errorTags = const {},
  });

  final String firstSeenAt;
  final String lastEventAt;
  final Map<String, int> eventCounts;
  final List<AdminBehaviorEvent> recentEvents;
  final Map<String, int> errorTags;

  factory AdminUserBehavior.fromJson(Map<String, dynamic> j) {
    Map<String, int> parseIntMap(dynamic raw) {
      if (raw is! Map) return const {};
      return raw.map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0));
    }

    final rawRecent = j['recentEvents'];
    final recent = rawRecent is List
        ? rawRecent
            .whereType<Map>()
            .map((e) => AdminBehaviorEvent.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false)
        : const <AdminBehaviorEvent>[];

    return AdminUserBehavior(
      firstSeenAt: j['firstSeenAt']?.toString() ?? '',
      lastEventAt: j['lastEventAt']?.toString() ?? '',
      eventCounts: parseIntMap(j['eventCounts']),
      recentEvents: recent,
      errorTags: parseIntMap(j['errorTags']),
    );
  }
}

class AdminUserDetail {
  const AdminUserDetail({
    required this.profile,
    this.prefs = const AdminUserPrefs(),
    this.summary = const AdminUserSummary(),
    this.results = const [],
    this.recentAttempts = const [],
    this.allAttemptsCompact = const [],
    this.behavior = const AdminUserBehavior(),
    this.claims = const [],
  });

  final AdminUserRecord profile;
  final AdminUserPrefs prefs;
  final AdminUserSummary summary;
  final List<AdminUserExamResult> results;
  final List<AdminUserAttempt> recentAttempts;
  final List<AdminCompactAttempt> allAttemptsCompact;
  final AdminUserBehavior behavior;
  final List<AdminGuaranteeClaim> claims;

  factory AdminUserDetail.fromJson(Map<String, dynamic> j) {
    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) builder) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => builder(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    }

    return AdminUserDetail(
      profile: AdminUserRecord.fromJson(
        j['profile'] is Map ? Map<String, dynamic>.from(j['profile'] as Map) : const {},
      ),
      prefs: AdminUserPrefs.fromJson(
        j['prefs'] is Map ? Map<String, dynamic>.from(j['prefs'] as Map) : const {},
      ),
      summary: AdminUserSummary.fromJson(
        j['summary'] is Map ? Map<String, dynamic>.from(j['summary'] as Map) : const {},
      ),
      results: parseList(j['results'], AdminUserExamResult.fromJson),
      recentAttempts: parseList(j['recentAttempts'], AdminUserAttempt.fromJson),
      allAttemptsCompact: parseList(j['allAttemptsCompact'], AdminCompactAttempt.fromJson),
      behavior: AdminUserBehavior.fromJson(
        j['behavior'] is Map ? Map<String, dynamic>.from(j['behavior'] as Map) : const {},
      ),
      claims: parseList(j['claims'], AdminGuaranteeClaim.fromJson),
    );
  }
}

class AdminDashboardSnapshot {
  const AdminDashboardSnapshot({
    this.stats = const AdminOverviewStats(),
    this.users = const [],
    this.reports = const [],
    this.claims = const [],
    this.logs = const [],
  });

  final AdminOverviewStats stats;
  final List<AdminUserRecord> users;
  final List<AdminErrorReport> reports;
  final List<AdminGuaranteeClaim> claims;
  final List<AdminSystemLog> logs;

  int get openReportsCount => reports.where((r) => !r.isResolved).length;
  int get pendingClaimsCount => claims.where((c) => c.isPending).length;

  factory AdminDashboardSnapshot.fromJson(Map<String, dynamic> j) {
    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) builder) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => builder(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    }

    final rawStats = j['stats'];
    final stats = rawStats is Map
        ? AdminOverviewStats.fromJson(Map<String, dynamic>.from(rawStats))
        : const AdminOverviewStats();

    return AdminDashboardSnapshot(
      stats: stats,
      users: parseList(j['users'], AdminUserRecord.fromJson),
      reports: parseList(j['reports'], AdminErrorReport.fromJson),
      claims: parseList(j['claims'], AdminGuaranteeClaim.fromJson),
      logs: parseList(j['logs'], AdminSystemLog.fromJson),
    );
  }
}
