import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import '../brand.dart';
import 'achievements.dart';
import 'admin_models.dart';
import 'analytics_service.dart';
import 'avatar_processor.dart';
import 'billing_service.dart';
import 'cloud_progress_store.dart';
import 'drill_report.dart';
import 'edtech_metrics.dart';

export 'admin_models.dart';
export 'billing_service.dart' show BillingException, BillingService;
export 'drill_report.dart';
import 'entitlement.dart';
import 'firebase_auth_bridge.dart';
import 'sound_service.dart';
import 'sync_logic.dart';
import 'user_account.dart';

/// Central application state for Baigorpor v2.
class AppState extends ChangeNotifier {
  AppState({
    required this.content,
    required this.store,
    required List<Attempt> attempts,
    required Map<String, CardState> cards,
    required List<ExamResult> results,
    String? trackId,
    String? dreamRole,
    ThemeMode themeMode = ThemeMode.light,
    double quizFontSize = 16.0,
    bool useLoopedFont = false,
    bool soundEnabled = true,
    int targetDays = 48,
    String? targetExamDate,
    int srsReviewCount = 0,
    String? lastSrsReviewDate,
    int webbookCompletedChapters = 0,
    int lawConsultCount = 0,
    int bestDrillStreak = 0,
    int drillCountLimit = 15,
    int dailyGoalCount = 10,
    String? drillCategory,
    String? drillCluster,
    Map<String, int>? errorTagCounts,
    String? avatarBase64,
    UserAccount? account,
    bool? hasEnteredApp,
    FunnelTelemetry? telemetry,
    ExamPassEntitlement? entitlement,
    Map<String, String>? cohortRarity,
    BillingService? billing,
    bool isAdmin = false,
    this.allowBetaUnlock = true,
    this.pendingDraft,
  })  : _attempts = attempts,
        _results = results,
        _trackId = trackId ?? content.taxonomy.defaultTrack ?? 'bachelor',
        _dreamRole = dreamRole ?? Brand.dreamRoles.first,
        _themeMode = themeMode,
        _quizFontSize = quizFontSize,
        _useLoopedFont = useLoopedFont,
        _soundEnabled = soundEnabled,
        _targetDays = targetDays,
        _targetExamDate = targetExamDate,
        _srsReviewCount = srsReviewCount,
        _lastSrsReviewDate = lastSrsReviewDate,
        _webbookCompletedChapters = webbookCompletedChapters,
        _lawConsultCount = lawConsultCount,
        _bestDrillStreak = bestDrillStreak,
        _drillCountLimit = drillCountLimit.clamp(1, 30),
        _dailyGoalCount = dailyGoalCount.clamp(5, 30),
        _drillCategory = drillCategory,
        _drillCluster = drillCluster,
        _errorTagCounts = Map<String, int>.from(errorTagCounts ?? const {}),
        _avatarBase64 = avatarBase64,
        _account = account,
        _hasEnteredApp = hasEnteredApp ?? (account != null || attempts.isNotEmpty),
        _telemetry = telemetry ?? FunnelTelemetry(),
        _entitlement = entitlement ?? const ExamPassEntitlement(),
        _cohortRarity = Map<String, String>.from(cohortRarity ?? const {}),
        _isAdmin = isAdmin,
        billing = billing ?? const FirebaseBillingService(),
        deck = MisconceptionDeck(content, cards) {
    if (store is CloudProgressStore) {
      (store as CloudProgressStore).addListener(notifyListeners);
    }
    SoundService.instance.enabled = _soundEnabled;
    _rebuildProgress();
    _telemetry.record('app_opened');
    if (account != null && !account.isGuest && !isAdmin) {
      unawaited(refreshAdminStatus());
    }
  }

  @override
  void dispose() {
    if (store is CloudProgressStore) {
      (store as CloudProgressStore).removeListener(notifyListeners);
    }
    super.dispose();
  }

  final ContentBundle content;
  final ProgressStore store;
  final BillingService billing;
  final bool allowBetaUnlock;
  final FirebaseAuthBridge auth = const FirebaseAuthBridge();
  MisconceptionDeck deck;

  List<Attempt> _attempts;
  List<ExamResult> _results;
  late Progress _progress;
  String _trackId;
  String _dreamRole;
  ThemeMode _themeMode;
  double _quizFontSize;
  bool _useLoopedFont;
  bool _soundEnabled;
  int _targetDays;
  String? _targetExamDate;
  String? _lastSrsReviewDate;
  int _webbookCompletedChapters = 0;
  Uri? _pendingDeepLinkUri;
  bool _pendingInstallGuide = false;

  int currentTab = 0;
  int practiceSubTab = 0; // 0=hub, 1=quiz, 3=mistake, 4=result, 5=drillResult
  ExamSession? activeSession;
  ExamSession? lastSession;
  ExamSession? pendingDraft;
  ExamResult? lastResult;
  DrillSessionReport? lastDrillReport;

  int _srsReviewCount = 0;
  int _lawConsultCount = 0;
  int _bestDrillStreak = 0;
  int _drillCountLimit = 15;
  int _dailyGoalCount = 10;
  String? _drillCategory;
  String? _drillCluster;
  String? _pendingPaywallPlan;
  int _activeDrillStreak = 0;
  int _activeDrillMaxStreak = 0;
  final Map<String, Confidence> _activeDrillConfidence = {};
  Map<String, int> _errorTagCounts;
  String? _avatarBase64;
  Uint8List? _avatarBytesCache;
  bool _avatarCacheSynced = false;
  UserAccount? _account;
  bool _hasEnteredApp;
  FunnelTelemetry _telemetry;
  ExamPassEntitlement _entitlement;
  Map<String, String> _cohortRarity;
  final Set<String> _unlockedBadgeIds = {};
  final List<EdTechAchievement> pendingToasts = [];
  late List<AchievementProgress> _achievements;

  Progress get progress => _progress;
  List<AchievementProgress> get achievements => List.unmodifiable(_achievements);
  int? get cohortSampleSize => int.tryParse(_cohortRarity['_sampleSize'] ?? '');
  bool get hasLiveCohortRarity => (cohortSampleSize ?? 0) >= 20;
  Map<String, int> get errorTagCounts => Map.unmodifiable(_errorTagCounts);
  FunnelTelemetry get telemetry => _telemetry;
  ExamPassEntitlement get entitlement => _entitlement;
  bool get hasExamPass => _isAdmin || (allowBetaUnlock && Brand.betaUnlockAll) || _entitlement.isUnlockedAt();
  bool get isFocusQuizActive =>
      currentTab == 1 && practiceSubTab == 1 && activeSession != null && !activeSession!.finished;
  int get bestDrillStreak => _bestDrillStreak;
  int get drillCountLimit => _drillCountLimit;
  int get dailyGoalCount => _dailyGoalCount;
  String? get drillCategory => _drillCategory;
  String? get pendingPaywallPlan => _pendingPaywallPlan;

  String? takePendingPaywallPlan() {
    final p = _pendingPaywallPlan;
    _pendingPaywallPlan = null;
    return p;
  }

  /// Number of questions attempted on today's local calendar date.
  int todayAttemptCount([DateTime? now]) {
    final ref = (now ?? DateTime.now()).toLocal();
    var count = 0;
    for (final a in _attempts) {
      final d = a.at.toLocal();
      if (d.year == ref.year && d.month == ref.month && d.day == ref.day) {
        count++;
      }
    }
    return count;
  }

  /// Number of Drill-mode questions attempted on today's local calendar date.
  int todayDrillAttemptCount([DateTime? now]) {
    final ref = (now ?? DateTime.now()).toLocal();
    var count = 0;
    for (final a in _attempts) {
      if (a.mode != 'drill') continue;
      final d = a.at.toLocal();
      if (d.year == ref.year && d.month == ref.month && d.day == ref.day) {
        count++;
      }
    }
    return count;
  }

  /// Remaining free drill questions today for users without an active Pass.
  int remainingFreeDrillCount([DateTime? now]) =>
      hasExamPass ? 30 : math.max(0, Brand.freeDailyDrillLimit - todayDrillAttemptCount(now));

  bool isDailyDrillQuotaExceeded([DateTime? now]) =>
      !hasExamPass && remainingFreeDrillCount(now) <= 0;

  /// Completed Mock Exams (`>= 30` items, excluding 10-item initial Diagnostic).
  int get completedMockExamCount =>
      _results.where((r) => !r.id.startsWith('diag:') && r.total >= 30).length;

  int get remainingFreeMockCount =>
      hasExamPass ? 999 : math.max(0, Brand.freeMockLimit - completedMockExamCount);

  bool get isMockQuotaExceeded => !hasExamPass && remainingFreeMockCount <= 0;

  /// Consecutive local calendar days with >= 1 answered item OR flashcard review
  /// (stays alive until today ends).
  int dailyFlameStreak([DateTime? now]) {
    final activeDays = <DateTime>{};
    for (final a in _attempts) {
      final d = a.at.toLocal();
      activeDays.add(DateTime(d.year, d.month, d.day));
    }
    if (_lastSrsReviewDate != null) {
      final srsDay = _parseDayKey(_lastSrsReviewDate!);
      if (srsDay != null) activeDays.add(srsDay);
    }
    if (activeDays.isEmpty) return 0;
    final ref = (now ?? DateTime.now()).toLocal();
    var cursor = DateTime(ref.year, ref.month, ref.day);
    if (!activeDays.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!activeDays.contains(cursor)) return 0;
    }
    var streak = 0;
    while (activeDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static String _dayKey(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year.toString().padLeft(4, '0')}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  static DateTime? _parseDayKey(String raw) {
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static int _parseWebbookChapters(Map<String, dynamic>? telemetryMap) {
    final raw = telemetryMap?['webbook_v1'];
    if (raw is! String || raw.isEmpty) return 0;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return 0;
      final completed = decoded['completedSlugs'];
      if (completed is! Map) return 0;
      return completed.values.where((v) => v == true).length;
    } catch (_) {
      return 0;
    }
  }

  bool get hasReviewedFlashcardToday {
    return _lastSrsReviewDate == _dayKey(DateTime.now());
  }

  bool hasStartedFlameToday([DateTime? now]) =>
      todayAttemptCount(now) > 0 || _lastSrsReviewDate == _dayKey(now ?? DateTime.now());
  bool hasCompletedDailyGoal([DateTime? now]) => todayAttemptCount(now) >= _dailyGoalCount;

  static const List<String> _dailyQuotes = [
    'วันละ 10 ข้ออย่างสม่ำเสมอ ชนะการโหมอ่านก่อนสอบ 3 วันแบบขาดลอย',
    'ข้อที่ทำผิดวันนี้ คือคะแนนที่จะได้คืนฟรีในห้องสอบจริง',
    'ก.พ. ไม่ได้วัดว่าใครจำได้เยอะที่สุด แต่วัดว่าใครพลาดน้อยที่สุดภายใต้เวลาจำกัด',
    'อย่าให้ความลังเลขโมยคะแนน — เชื่อในหลักการที่ฝึกซ้ำจนขึ้นใจ',
    'เป้าหมายข้าราชการอยู่ไม่ไกล สะสมความแม่นทีละวันให้เป็นนิสัย',
    'กฎหมายจำที่หลักใหญ่และข้อยกเว้น อังกฤษจำที่โครงสร้าง คณิตจำที่การเช็กหน่วย',
    'ทุกนาทีที่ซ้อมคุมเวลา 90 วินาที/ข้อ จะช่วยให้ใจนิ่งมากในสนามจริง',
  ];

  /// Returns today's contextual motivational fuel + daily flame progress copy.
  ({String quote, String statusHeadline, String actionHint}) dailyFuel([DateTime? now]) {
    final ref = (now ?? DateTime.now()).toLocal();
    final daySeed = DateTime(ref.year, ref.month, ref.day).difference(DateTime(2026, 1, 1)).inDays.abs();
    final quote = _dailyQuotes[daySeed % _dailyQuotes.length];
    final todayDone = todayAttemptCount(ref);
    final streak = dailyFlameStreak(ref);

    if (todayDone >= _dailyGoalCount) {
      return (
        quote: quote,
        statusHeadline: 'จุดไฟครบเป้าวันนี้แล้ว ($todayDone/$_dailyGoalCount ข้อ)',
        actionHint: 'ไฟต่อเนื่อง $streak วันติด • ทำต่อเพื่อเพิ่มความชัวร์ได้อีก',
      );
    }
    if (todayDone > 0) {
      final remain = _dailyGoalCount - todayDone;
      return (
        quote: quote,
        statusHeadline: 'ไฟติดแล้ววันนี้ ($todayDone/$_dailyGoalCount ข้อ)',
        actionHint: 'ทำเพิ่มอีก $remain ข้อเพื่อปิดเป้าประจำวัน (สะสม $streak วันติด)',
      );
    }
    if (streak > 0) {
      return (
        quote: quote,
        statusHeadline: 'ไฟสะสม $streak วันติด • รอเติมไฟวันนี้',
        actionHint: 'เริ่มทำเพียง 1 ข้อเพื่อต่อไฟวันที่ ${streak + 1} ไม่ให้ดับ!',
      );
    }
    return (
      quote: quote,
      statusHeadline: 'พร้อมจุดไฟวันแรก (เป้า $_dailyGoalCount ข้อ/วัน)',
      actionHint: 'เริ่มฝึกวันละนิดเพื่อปั้นเส้นทาง $_dreamRole ให้อีก $_targetDays วัน',
    );
  }
  String? get drillCluster => _drillCluster;
  int get activeDrillStreak => _activeDrillStreak;
  int get activeDrillMaxStreak => _activeDrillMaxStreak;
  bool get canPurchasePass => ExamPassEntitlement.canPurchasePass(currentUser);
  PassGuaranteeStatus get guaranteeStatus => _entitlement.guaranteeStatus(
        attemptsDone: _attempts.length,
        mocksDone: _results.length,
      );
  CalibrationReport get calibrationReport => CalibrationReport.analyze(_attempts);
  FluencyReport get fluencyReport => FluencyReport.analyze(_attempts);

  /// Compares first half vs second half of attempts chronologically (Pre -> Recent accuracy).
  (double?, double?) masteryGain() {
    if (_attempts.length < 6) return (null, null);
    final mid = _attempts.length ~/ 2;
    final first = _attempts.sublist(0, mid);
    final recent = _attempts.sublist(mid);
    final firstRate = first.where((a) => a.correct).length / first.length;
    final recentRate = recent.where((a) => a.correct).length / recent.length;
    return (firstRate, recentRate);
  }
  UserAccount get currentUser =>
      _account ??
      UserAccount(
        id: 'guest_local',
        displayName: 'ผู้สอบ ก.พ. (Guest)',
        email: 'บันทึกข้อมูลไว้ในเครื่องนี้',
        provider: AuthProviderType.guest,
        createdAt: DateTime.now(),
      );
  bool get isSignedIn => _account != null && !_account!.isGuest;
  bool get hasEnteredApp => _hasEnteredApp;
  bool get isEmailVerified => auth.isEmailVerified;
  bool get needsRecentLoginForDelete => auth.needsRecentLoginForDelete;
  SyncStateSnapshot get syncState =>
      store is CloudProgressStore ? (store as CloudProgressStore).syncState : const SyncStateSnapshot();
  List<Attempt> get attempts => List.unmodifiable(_attempts);
  List<ExamResult> get results => List.unmodifiable(_results);
  String get trackId => _trackId;
  String get dreamRole => _dreamRole;
  String? get avatarBase64 => _avatarBase64;
  bool get hasCustomAvatar => avatarBytes != null;
  Uint8List? get avatarBytes {
    if (_avatarCacheSynced) return _avatarBytesCache;
    _avatarCacheSynced = true;
    final raw = _avatarBase64;
    if (raw == null || raw.isEmpty) {
      _avatarBytesCache = null;
      return null;
    }
    try {
      _avatarBytesCache = base64Decode(raw);
    } catch (_) {
      _avatarBytesCache = null;
    }
    return _avatarBytesCache;
  }
  ThemeMode get themeMode => _themeMode;
  double get quizFontSize => _quizFontSize;
  bool get useLoopedFont => _useLoopedFont;
  String get activeFontFamily =>
      _useLoopedFont ? Brand.loopedFontFamily : Brand.modernFontFamily;
  bool get soundEnabled => _soundEnabled;
  int get targetDays {
    if (_targetExamDate != null) {
      final target = _parseDayKey(_targetExamDate!);
      if (target != null) {
        final now = DateTime.now().toLocal();
        final today = DateTime(now.year, now.month, now.day);
        return target.difference(today).inDays.clamp(0, 365);
      }
    }
    return _targetDays;
  }

  int get webbookCompletedChapters => _webbookCompletedChapters;

  bool takePendingInstallGuide() {
    if (!_pendingInstallGuide) return false;
    _pendingInstallGuide = false;
    return true;
  }
  bool get isZeroState => _attempts.isEmpty;

  ExamTrack get currentTrack =>
      content.taxonomy.tracks[_trackId] ??
      const ExamTrack(id: 'bachelor', label: 'ปริญญาตรี', passMarks: {'A1': 0.60, 'A2': 0.50, 'A3': 0.60});

  /// Rank 0..5 computed strictly from real exam/practice readiness, aligned with badge gates.
  int get masteryRank {
    if (_attempts.isEmpty) return 0;
    final passMarks = _progress.passMarks(track: _trackId);
    final seals = _progress.seals(track: _trackId, minAnswered: 10);
    var cleared = seals.values.where((s) => s == SealState.cleared).length;
    final passedMiniOrMore = _results.any((r) => r.total >= 30 && r.passesGates(passMarks));
    if (passedMiniOrMore && cleared < 3) cleared = 3;
    final passedFull100 = _results.any((r) => r.total >= 100 && r.passesGates(passMarks));
    if (passedFull100 && cleared == seals.length) return 5;
    if (cleared >= 3) return 4;
    if (cleared == 2) return 3;
    if (cleared == 1) return 2;
    return 1;
  }

  String get masteryRankTitle => switch (masteryRank) {
        0 => 'ยังไม่วัดระดับ',
        1 => 'ระดับ 1/5 • ตั้งต้น',
        2 => 'ระดับ 2/5 • ใส่แว่น',
        3 => 'ระดับ 3/5 • พกดินสอ',
        4 => 'ระดับ 4/5 • ว่าที่ข้าราชการ',
        _ => 'ระดับ 5/5 • มงกุฎ ก.พ.',
      };

  static Future<AppState> load(ContentBundle content, ProgressStore store) async {
    if (store is CloudProgressStore) {
      await store.pullFromCloudIfAvailable();
    }
    final attempts = await store.loadAttempts();
    final results = await store.loadResults();
    final cardsMap = await store.loadMap('srs_cards');
    final prefsMap = await store.loadMap('prefs');
    final accountMap = await store.loadMap('account');
    final telemetryMap = await store.loadMap('telemetry');
    final entitlementMap = await store.loadMap('entitlement');
    final rarityMap = await store.loadMap('cohort_rarity');
    final draftMap = await store.loadDraft();
    final authAccount = const FirebaseAuthBridge().currentAccount();
    final byId = {for (final i in content.items) i.id: i};
    final restoredDraft = draftMap == null ? null : ExamSession.fromJson(draftMap, byId);
    return AppState(
      content: content,
      store: store,
      attempts: attempts,
      results: results,
      cards: MisconceptionDeck.statesFromJson(cardsMap),
      trackId: prefsMap?['track'] as String?,
      dreamRole: prefsMap?['role'] as String?,
      themeMode: (prefsMap?['dark'] as bool? ?? false) ? ThemeMode.dark : ThemeMode.light,
      quizFontSize: (prefsMap?['quizFs'] as num?)?.toDouble() ?? 16.0,
      useLoopedFont: prefsMap?['loopedFont'] as bool? ?? false,
      soundEnabled: prefsMap?['sound'] as bool? ?? true,
      targetDays: (prefsMap?['targetDays'] as num?)?.toInt() ?? 48,
      targetExamDate: prefsMap?['targetExamDate'] as String?,
      srsReviewCount: (prefsMap?['srsReviews'] as num?)?.toInt() ?? 0,
      lastSrsReviewDate: prefsMap?['lastSrsDate'] as String?,
      lawConsultCount: (prefsMap?['lawConsults'] as num?)?.toInt() ?? 0,
      bestDrillStreak: (prefsMap?['bestStreak'] as num?)?.toInt() ?? 0,
      drillCountLimit: ((prefsMap?['drillCount'] as num?)?.toInt() ?? 15).clamp(1, 30),
      dailyGoalCount: ((prefsMap?['dailyGoal'] as num?)?.toInt() ?? 10).clamp(5, 30),
      drillCategory: prefsMap?['drillCat'] as String?,
      drillCluster: prefsMap?['drillCluster'] as String?,
      errorTagCounts: (prefsMap?['errorTags'] as Map?)?.map(
        (k, v) => MapEntry(k.toString(), (v as num).toInt()),
      ),
      avatarBase64: prefsMap?['avatarB64'] as String?,
      account: authAccount ?? UserAccount.fromJson(accountMap),
      hasEnteredApp: (prefsMap?['entered'] as bool?) ?? (authAccount != null),
      telemetry: FunnelTelemetry.fromJson(telemetryMap),
      webbookCompletedChapters: _parseWebbookChapters(telemetryMap),
      entitlement: ExamPassEntitlement.fromJson(entitlementMap),
      cohortRarity: rarityMap?.map((k, v) => MapEntry(k.toString(), v.toString())),
      pendingDraft: (restoredDraft != null && !restoredDraft.finished) ? restoredDraft : null,
    );
  }

  void _rebuildProgress({bool emitToast = false}) {
    _progress = Progress(content, _attempts);
    final recalledCards = deck.states.values.where((c) => c.reps >= 1).length;
    _achievements = AchievementEngine.evaluate(
      content: content,
      progress: _progress,
      attempts: _attempts,
      results: _results,
      trackId: _trackId,
      srsReviews: _srsReviewCount,
      lawConsults: _lawConsultCount,
      srsRecalledCards: recalledCards,
      cohortRarity: _cohortRarity.isEmpty ? null : _cohortRarity,
    );
    var newlyUnlocked = false;
    for (final item in _achievements) {
      if (item.unlocked && _unlockedBadgeIds.add(item.badge.id) && emitToast) {
        pendingToasts.add(item.badge);
        HapticFeedback.mediumImpact();
        newlyUnlocked = true;
      }
    }
    if (newlyUnlocked) {
      unawaited(store.saveMap('telemetry', _telemetryPayload()));
    }
  }

  Map<String, dynamic> _telemetryPayload() => {
        ..._telemetry.toJson(),
        'unlockedBadges': [
          for (final a in _achievements)
            if (a.unlocked) a.badge.id,
        ],
      };

  void _trackEvent(String event, {Map<String, dynamic>? params}) {
    _telemetry.record(event, params: params);
    unawaited(store.saveMap('telemetry', _telemetryPayload()));
  }

  void recordPaywallViewed() {
    _trackEvent('paywall_viewed');
    notifyListeners();
  }

  void dismissToast() {
    if (pendingToasts.isEmpty) return;
    pendingToasts.removeAt(0);
    notifyListeners();
  }

  void recordLawConsult() {
    _lawConsultCount++;
    _rebuildProgress(emitToast: true);
    _trackEvent('law_consulted');
    unawaited(_savePrefs());
    notifyListeners();
  }

  Future<void> recordErrorReflection(String tag) async {
    _errorTagCounts[tag] = (_errorTagCounts[tag] ?? 0) + 1;
    await _savePrefs();
    notifyListeners();
  }

  void recordDrillStreak(int streak) {
    if (streak <= _bestDrillStreak) return;
    _bestDrillStreak = streak;
    unawaited(_savePrefs());
  }

  Future<void> _savePrefs() => store.saveMap('prefs', {
        'track': _trackId,
        'role': _dreamRole,
        'dark': _themeMode == ThemeMode.dark,
        'quizFs': _quizFontSize,
        'loopedFont': _useLoopedFont,
        'sound': _soundEnabled,
        'targetDays': _targetDays,
        if (_targetExamDate != null) 'targetExamDate': _targetExamDate,
        'srsReviews': _srsReviewCount,
        if (_lastSrsReviewDate != null) 'lastSrsDate': _lastSrsReviewDate,
        'lawConsults': _lawConsultCount,
        'bestStreak': _bestDrillStreak,
        'drillCount': _drillCountLimit,
        'dailyGoal': _dailyGoalCount,
        'drillCat': _drillCategory,
        'drillCluster': _drillCluster,
        'errorTags': _errorTagCounts,
        'avatarB64': _avatarBase64,
        'entered': _hasEnteredApp,
      });

  Future<void> _refreshStateFromStore() async {
    _attempts = await store.loadAttempts();
    _results = await store.loadResults();
    final cardsMap = await store.loadMap('srs_cards');
    deck = MisconceptionDeck(content, MisconceptionDeck.statesFromJson(cardsMap));
    final prefsMap = await store.loadMap('prefs');
    if (prefsMap != null) {
      _trackId = (prefsMap['track'] as String?) ?? _trackId;
      _dreamRole = (prefsMap['role'] as String?) ?? _dreamRole;
      if (prefsMap['dark'] is bool) {
        _themeMode = (prefsMap['dark'] as bool) ? ThemeMode.dark : ThemeMode.light;
      }
      _quizFontSize = (prefsMap['quizFs'] as num?)?.toDouble() ?? _quizFontSize;
      if (prefsMap['loopedFont'] is bool) {
        _useLoopedFont = prefsMap['loopedFont'] as bool;
      }
      if (prefsMap['sound'] is bool) {
        _soundEnabled = prefsMap['sound'] as bool;
        SoundService.instance.enabled = _soundEnabled;
      }
      _targetDays = (prefsMap['targetDays'] as num?)?.toInt() ?? _targetDays;
      if (prefsMap['targetExamDate'] is String) {
        _targetExamDate = prefsMap['targetExamDate'] as String;
      }
      _srsReviewCount = (prefsMap['srsReviews'] as num?)?.toInt() ?? _srsReviewCount;
      if (prefsMap['lastSrsDate'] is String) {
        _lastSrsReviewDate = prefsMap['lastSrsDate'] as String;
      }
      _lawConsultCount = (prefsMap['lawConsults'] as num?)?.toInt() ?? _lawConsultCount;
      _bestDrillStreak = (prefsMap['bestStreak'] as num?)?.toInt() ?? _bestDrillStreak;
      _drillCountLimit = ((prefsMap['drillCount'] as num?)?.toInt() ?? _drillCountLimit).clamp(1, 30);
      _dailyGoalCount = ((prefsMap['dailyGoal'] as num?)?.toInt() ?? _dailyGoalCount).clamp(5, 30);
      if (prefsMap.containsKey('drillCat')) {
        _drillCategory = prefsMap['drillCat'] as String?;
      }
      if (prefsMap.containsKey('drillCluster')) {
        _drillCluster = prefsMap['drillCluster'] as String?;
      }
      if (prefsMap['errorTags'] is Map) {
        _errorTagCounts = (prefsMap['errorTags'] as Map).map(
          (k, v) => MapEntry(k.toString(), (v as num).toInt()),
        );
      }
      if (prefsMap.containsKey('avatarB64')) {
        _avatarBase64 = prefsMap['avatarB64'] as String?;
        _avatarCacheSynced = false;
      }
    }
    final storedAccount = UserAccount.fromJson(await store.loadMap('account'));
    if (storedAccount != null && (_account == null || storedAccount.id == _account!.id)) {
      _account = storedAccount;
    }
    final rawTelemetryMap = await store.loadMap('telemetry');
    _telemetry = FunnelTelemetry.fromJson(rawTelemetryMap);
    _webbookCompletedChapters = _parseWebbookChapters(rawTelemetryMap);
    _entitlement = ExamPassEntitlement.fromJson(await store.loadMap('entitlement'));
    final rarityMap = await store.loadMap('cohort_rarity');
    if (rarityMap != null) {
      _cohortRarity = rarityMap.map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    _rebuildProgress(emitToast: false);
  }

  Future<void> _hydrateAfterSignIn() async {
    if (store is CloudProgressStore) {
      await (store as CloudProgressStore).pullFromCloudIfAvailable();
      await _refreshStateFromStore();
    } else if (_account != null) {
      await store.saveMap('account', _account!.toJson());
    }
    await refreshAdminStatus();
  }

  Future<void> syncNow() async {
    if (store is CloudProgressStore) {
      await (store as CloudProgressStore).retryPendingSync();
      await _refreshStateFromStore();
      notifyListeners();
    }
  }

  Future<void> continueAsGuest() async {
    _account = await auth.signInAsGuest();
    _hasEnteredApp = true;
    if (store is CloudProgressStore) {
      await (store as CloudProgressStore).setLocalOwner(uid: _account!.id, isGuest: true);
    }
    await store.saveMap('account', _account!.toJson());
    await _savePrefs();
    _trackEvent('auth_guest_started');
    _replayPendingDeepLink();
    notifyListeners();
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
    String? displayName,
    bool isSignUp = false,
  }) async {
    final safeName = displayName == null ? null : SyncLogic.sanitizeDisplayName(displayName);
    _account = await auth.signInWithEmail(
      email: email,
      password: password,
      displayName: safeName,
      isSignUp: isSignUp,
    );
    _hasEnteredApp = true;
    await _hydrateAfterSignIn();
    await _savePrefs();
    _trackEvent('auth_signed_in', params: {'provider': 'email', 'signUp': isSignUp});
    _replayPendingDeepLink();
    notifyListeners();
  }

  Future<void> signInWithProvider(AuthProviderType provider) async {
    _account = await auth.signInWithProvider(provider);
    _hasEnteredApp = true;
    await _hydrateAfterSignIn();
    await _savePrefs();
    _trackEvent('auth_signed_in', params: {'provider': provider.name});
    _replayPendingDeepLink();
    notifyListeners();
  }

  void _replayPendingDeepLink() {
    final pending = _pendingDeepLinkUri;
    if (pending == null) return;
    _pendingDeepLinkUri = null;
    applyDeepLinkUri(pending);
  }

  Future<void> sendPasswordReset(String email) => auth.sendPasswordReset(email);

  Future<void> updatePassword(String newPassword, {String? currentPassword}) =>
      auth.updatePassword(newPassword, currentPassword: currentPassword);

  /// Refreshes cloud progress and server-authoritative paid entitlement.
  Future<void> refreshEntitlement() => syncNow();

  /// Creates a Stripe Checkout session (`PromptPay` + `Card`) for a signed-in non-guest account.
  Future<Uri> startWebCheckout(ExamPassTier tier, {Uri? returnBaseUri}) async {
    if (!canPurchasePass) {
      throw const BillingException(
        'กรุณาเข้าสู่ระบบหรือเชื่อมบัญชีถาวรก่อนชำระเงิน เพื่อให้สิทธิ์ผูกกับบัญชีอย่างปลอดภัย',
        code: 'guest-account',
      );
    }
    _trackEvent('checkout_started', params: {'tier': tier.name});
    return billing.createStripeCheckout(
      tier: tier,
      returnBaseUri: returnBaseUri ?? Uri.base,
    );
  }

  /// Verifies an Apple StoreKit receipt (StoreKit 2 JWS or legacy PKCS7 Base64)
  /// on the server and refreshes the account entitlement immediately.
  Future<void> verifyAppleReceipt({
    required String productId,
    required String serverVerificationData,
    String? purchaseId,
    required bool isRestore,
  }) async {
    if (!canPurchasePass) {
      throw const BillingException(
        'กรุณาเข้าสู่ระบบหรือเชื่อมบัญชีถาวรก่อนยืนยันการซื้อ',
        code: 'guest-account',
      );
    }
    await billing.verifyAppleReceipt(
      productId: productId,
      serverVerificationData: serverVerificationData,
      purchaseId: purchaseId,
      isRestore: isRestore,
    );
    await refreshEntitlement();
    _trackEvent(isRestore ? 'apple_iap_restored' : 'apple_iap_purchased', params: {'productId': productId});
  }

  /// Submits a Pass-or-Extend Guarantee extension request after client & server checks.
  Future<String> submitGuaranteeClaim({
    required String examSitting,
    required String proofNote,
  }) async {
    if (!canPurchasePass) {
      throw const BillingException('กรุณาเข้าสู่ระบบก่อนยื่นขอขยายเวลา');
    }
    if (!guaranteeStatus.isQualified) {
      throw const BillingException(
        'ยังไม่ครบเกณฑ์รับประกัน (Annual 365 + ซ้อม 400 ข้อ + Mock 2 ชุด)',
      );
    }
    final claimId = await billing.submitGuaranteeClaim(
      examSitting: examSitting,
      proofNote: proofNote,
    );
    _trackEvent('guarantee_claim_submitted');
    return claimId;
  }

  bool _isAdmin;
  bool get isAdmin => _isAdmin;

  Future<void> refreshAdminStatus() async {
    if (currentUser.isGuest) {
      if (_isAdmin) {
        _isAdmin = false;
        notifyListeners();
      }
      return;
    }
    final next = await billing.checkIsAdmin();
    if (next != _isAdmin) {
      _isAdmin = next;
      notifyListeners();
    }
  }

  /// Submits a question-error, outdated-law, or app issue report to the server inbox.
  Future<String> submitErrorReport({
    required ErrorReportCategory category,
    required String reason,
    String detail = '',
    String? itemId,
    String? itemLabel,
    String? screenContext,
  }) async {
    if (reason.trim().isEmpty) {
      throw const BillingException('กรุณาเลือกหรือกรอกหัวข้อปัญหาที่พบ');
    }
    final reportId = await billing.submitErrorReport(
      ErrorReportInput(
        category: category,
        reason: reason.trim(),
        detail: detail.trim(),
        itemId: itemId,
        itemLabel: itemLabel,
        screenContext: screenContext,
        trackId: _trackId,
      ),
    );
    _trackEvent('error_report_submitted', params: {'category': category.id});
    return reportId;
  }

  Future<AdminDashboardSnapshot> fetchAdminDashboard() => billing.fetchAdminDashboard();

  Future<AdminUserDetail> fetchAdminUserDetail(String targetUid) =>
      billing.fetchAdminUserDetail(targetUid);

  Future<void> adminResolveErrorReport({
    required String reportId,
    required String status,
    String adminNote = '',
  }) =>
      billing.resolveErrorReport(reportId: reportId, status: status, adminNote: adminNote);

  Future<void> adminReviewGuaranteeClaim({
    required String targetUid,
    required String claimId,
    required String decision,
    String adminNote = '',
  }) =>
      billing.reviewGuaranteeClaim(
        targetUid: targetUid,
        claimId: claimId,
        decision: decision,
        adminNote: adminNote,
      );

  Future<void> adminSetUserEntitlement({
    required String targetUid,
    required String tier,
    int? days,
    String note = '',
  }) =>
      billing.setUserEntitlement(
        targetUid: targetUid,
        tier: tier,
        days: days,
        note: note,
      );

  Future<void> adminSetAdminRole({
    required String targetUid,
    required bool isAdmin,
  }) =>
      billing.setAdminRole(
        targetUid: targetUid,
        isAdmin: isAdmin,
      );

  Future<bool> updateDisplayName(String name) async {
    final sanitized = SyncLogic.sanitizeDisplayName(name);
    if (sanitized == null) return false;

    // Save locally first so the UI never waits on the network.
    _account = currentUser.copyWith(displayName: sanitized);
    await store.saveMap('account', _account!.toJson());
    notifyListeners();

    // Sync to Firebase Auth in the background with a timeout; failures must not block or undo the rename.
    unawaited(
      auth
          .updateDisplayName(sanitized)
          .timeout(const Duration(seconds: 8))
          .catchError((Object e) {
        debugPrint('updateDisplayName remote sync skipped: $e');
      }),
    );
    return true;
  }

  /// Processes and saves a user-uploaded profile photo (center-cropped square PNG).
  Future<bool> updateProfilePhotoFromBytes(Uint8List rawBytes) async {
    final encoded = await processProfilePhotoToBase64(rawBytes);
    if (encoded == null) return false;
    await setAvatarBase64(encoded);
    _trackEvent('profile_photo_updated');
    return true;
  }

  /// Directly sets or clears the base64 profile avatar and persists to prefs/cloud.
  Future<void> setAvatarBase64(String? b64) async {
    _avatarBase64 = (b64 == null || b64.isEmpty) ? null : b64;
    _avatarCacheSynced = false;
    await _savePrefs();
    notifyListeners();
  }

  /// Removes the uploaded custom profile photo.
  Future<void> removeProfilePhoto() => setAvatarBase64(null);

  Future<void> sendEmailVerification() => auth.sendEmailVerification();

  Future<void> refreshUser() async {
    final refreshed = await auth.reloadUser();
    if (refreshed != null) {
      _account = refreshed;
      await store.saveMap('account', refreshed.toJson());
    }
    notifyListeners();
  }

  Future<void> _resetLearningSessionData() async {
    _attempts = const [];
    _results = const [];
    deck = MisconceptionDeck(content, const {});
    _srsReviewCount = 0;
    _lawConsultCount = 0;
    _bestDrillStreak = 0;
    _errorTagCounts = {};
    _avatarBase64 = null;
    _avatarBytesCache = null;
    _avatarCacheSynced = true;
    _telemetry = FunnelTelemetry();
    _entitlement = const ExamPassEntitlement();
    _unlockedBadgeIds.clear();
    pendingToasts.clear();
    activeSession = null;
    lastSession = null;
    pendingDraft = null;
    lastResult = null;
    lastDrillReport = null;
    _activeDrillStreak = 0;
    _activeDrillMaxStreak = 0;
    _activeDrillConfidence.clear();
    currentTab = 0;
    practiceSubTab = 0;
    _rebuildProgress(emitToast: false);
    if (store is CloudProgressStore) {
      await (store as CloudProgressStore).clearLocalSyncState();
    } else {
      await store.saveAttempts(const []);
      await store.saveResults(const []);
      await store.saveDraft(null);
      await store.saveMap('srs_cards', {});
      await store.saveMap('telemetry', {});
      await store.saveMap('entitlement', {});
    }
  }

  Future<void> signOut({bool preserveGuestLocalData = false}) async {
    final wasGuest = currentUser.isGuest;
    final previousUid = _account?.id;
    await auth.signOut();
    _account = null;
    _hasEnteredApp = false;
    _isAdmin = false;
    activeSession = null;
    if (wasGuest && preserveGuestLocalData) {
      if (store is CloudProgressStore) {
        await (store as CloudProgressStore).setLocalOwner(uid: previousUid, isGuest: true);
      }
    } else {
      await _resetLearningSessionData();
    }
    await store.saveMap('account', {});
    await _savePrefs();
    notifyListeners();
  }

  Future<void> deleteAccount({String? reauthPassword}) async {
    final provider = _account?.provider;
    if (auth.needsRecentLoginForDelete || (reauthPassword != null && reauthPassword.isNotEmpty)) {
      await auth.reauthenticate(password: reauthPassword, provider: provider);
    }
    final uid = _account?.id;
    if (store is CloudProgressStore && uid != null && uid.isNotEmpty && uid != 'guest_local') {
      await (store as CloudProgressStore).deleteCloudUserData(uid);
    }
    await auth.deleteCurrentUser();
    await _resetLearningSessionData();
    _account = null;
    _hasEnteredApp = false;
    _isAdmin = false;
    await store.saveMap('account', {});
    await _savePrefs();
    notifyListeners();
  }

  void setTab(int idx) {
    currentTab = idx;
    notifyListeners();
  }

  void setPracticeSubTab(int idx) {
    currentTab = 1;
    practiceSubTab = idx;
    notifyListeners();
  }

  void setTrack(String id) {
    if (_trackId == id) return;
    _trackId = id;
    unawaited(_savePrefs());
    notifyListeners();
  }

  /// Applies web/deep-link query parameters from Landing Page or Webbook
  /// (e.g. `?tab=laws`, `?track=master`, `?action=drill&category=A3&cluster=CL_LAW_ACT`).
  bool applyDeepLinkUri(Uri uri) {
    final q = uri.queryParameters;
    if (q.isEmpty) return false;

    final track = q['track']?.trim();
    if (track == 'bachelor' || track == 'master') {
      _trackId = track!;
    }

    final cat = q['category']?.trim().toUpperCase();
    final cluster = q['cluster']?.trim();
    final validCat = (cat != null && Brand.categoryOrder.contains(cat)) ? cat : null;
    final validCluster =
        (cluster != null && content.taxonomy.clusters.containsKey(cluster)) ? cluster : null;

    if (validCat != null || validCluster != null) {
      _drillCategory = validCat ?? content.taxonomy.clusters[validCluster]?.family;
      _drillCluster = validCluster;
    }

    final action = q['action']?.trim().toLowerCase();
    if (action == 'install') {
      _pendingInstallGuide = true;
      notifyListeners();
      return true;
    }
    if (action == 'paywall') {
      final rawPlan = q['plan']?.trim().toLowerCase();
      _pendingPaywallPlan = (rawPlan == 'sprint30' || rawPlan == 'season180' || rawPlan == 'annual365')
          ? rawPlan
          : 'annual365';
      notifyListeners();
      return true;
    }

    if (!hasEnteredApp && action != null && action.isNotEmpty) {
      // Preserve action deep-links across the Auth screen so users resume right where they clicked.
      _pendingDeepLinkUri = uri;
      notifyListeners();
      return true;
    }

    if (hasEnteredApp && action != null && action.isNotEmpty) {
      switch (action) {
        case 'diagnostic':
          startDiagnostic();
          return true;
        case 'drill':
          if (!startDrill(category: _drillCategory, cluster: _drillCluster)) {
            setPracticeSubTab(0);
          }
          return true;
        case 'mock':
          if (!startMockExam(count: 100)) {
            setPracticeSubTab(0);
          }
          return true;
      }
    }

    final tab = q['tab']?.trim().toLowerCase();
    switch (tab) {
      case 'today':
        setTab(0);
        return true;
      case 'practice':
        setPracticeSubTab(0);
        return true;
      case 'laws':
        setTab(2);
        return true;
      case 'progress':
        setTab(3);
        return true;
    }
    if (track != null || validCat != null || validCluster != null) {
      notifyListeners();
      return true;
    }
    return false;
  }

  void setDreamRole(String role) {
    _dreamRole = role;
    unawaited(_savePrefs());
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    unawaited(_savePrefs());
    notifyListeners();
  }

  void setQuizFontSize(double size) {
    _quizFontSize = size;
    unawaited(_savePrefs());
    notifyListeners();
  }

  /// Switches between modern loopless Thai font (`IBM Plex Sans Thai`) and
  /// looped government-exam style (`Sarabun`), persisted in user preferences.
  void setUseLoopedFont(bool useLooped) {
    if (_useLoopedFont == useLooped) return;
    _useLoopedFont = useLooped;
    unawaited(_savePrefs());
    notifyListeners();
  }

  /// Enables/disables tactile answer sound effects (`correct`, `wrong`, `streak`).
  void setSoundEnabled(bool enabled) {
    if (_soundEnabled == enabled) return;
    _soundEnabled = enabled;
    SoundService.instance.enabled = enabled;
    unawaited(_savePrefs());
    notifyListeners();
  }

  void setTargetDays(int days) {
    final clamped = days.clamp(1, 365);
    _targetDays = clamped;
    final now = DateTime.now().toLocal();
    final target = DateTime(now.year, now.month, now.day).add(Duration(days: clamped));
    _targetExamDate = _dayKey(target);
    unawaited(_savePrefs());
    notifyListeners();
  }

  /// Sets the daily question target used for the Daily Flame card.
  void setDailyGoalCount(int count) {
    final next = count.clamp(5, 30);
    if (_dailyGoalCount == next) return;
    _dailyGoalCount = next;
    unawaited(_savePrefs());
    notifyListeners();
  }

  /// Sets and locks the preferred Drill question count (max 30).
  void setDrillCountLimit(int count) {
    final next = count.clamp(1, 30);
    if (_drillCountLimit == next) return;
    _drillCountLimit = next;
    unawaited(_savePrefs());
    notifyListeners();
  }

  /// Sets and locks the preferred Drill category / sub-topic (`null` = คละ 3 หมวด).
  void setDrillScope({String? category, String? cluster}) {
    String? resolvedCategory = category;
    if (cluster != null && resolvedCategory == null) {
      resolvedCategory = content.taxonomy.clusters[cluster]?.family;
    }
    _drillCategory = resolvedCategory;
    _drillCluster = resolvedCategory == null ? null : cluster;
    unawaited(_savePrefs());
    notifyListeners();
  }

  void _resetActiveDrillMetrics() {
    _activeDrillStreak = 0;
    _activeDrillMaxStreak = 0;
    _activeDrillConfidence.clear();
  }

  void _attachExamDraftSync(ExamSession session) {
    if (session.mode != SessionMode.exam) return;
    session.addListener(() {
      if (!session.finished) {
        unawaited(store.saveDraft(session.toJson()));
      }
    });
    unawaited(store.saveDraft(session.toJson()));
  }

  void resumeDraftSession() {
    final draft = pendingDraft;
    if (draft == null) return;
    pendingDraft = null;
    activeSession = draft..start();
    _attachExamDraftSync(draft);
    setPracticeSubTab(1);
  }

  Future<void> discardDraftSession() async {
    pendingDraft = null;
    await store.saveDraft(null);
    notifyListeners();
  }

  int? _resolveDrillCount(int? requestedCount) {
    final base = (requestedCount ?? _drillCountLimit).clamp(1, 30);
    if (hasExamPass) return base;
    final rem = remainingFreeDrillCount();
    if (rem <= 0) {
      _trackEvent('free_drill_quota_blocked');
      return null;
    }
    return math.min(base, rem);
  }

  /// Launches Drill using the user's currently locked count & category/cluster scope.
  /// Returns `false` if a non-pass user has exhausted today's free daily quota.
  bool startConfiguredDrill() {
    if (_drillCategory == null && _drillCluster == null) {
      return startInterleavedDrill(count: _drillCountLimit);
    }
    return startDrill(category: _drillCategory, cluster: _drillCluster, count: _drillCountLimit);
  }

  bool startDrill({String? category, String? cluster, int? count}) {
    final effectiveCount = _resolveDrillCount(count);
    if (effectiveCount == null) return false;
    var pool = content.active.toList();
    if (category != null) {
      pool = pool.where((i) => i.category == category).toList();
    }
    if (cluster != null) {
      pool = pool.where((i) => i.cluster == cluster).toList();
    }
    if (pool.isEmpty) pool = content.active.toList();

    // Prioritize unseen and previously missed questions, shuffled within each tier.
    final seenIds = {for (final a in _attempts) a.itemId};
    final missedIds = {for (final m in _progress.mistakes()) m.id};
    final rnd = math.Random(DateTime.now().microsecondsSinceEpoch);
    final missed = pool.where((i) => missedIds.contains(i.id)).toList()..shuffle(rnd);
    final unseen = pool.where((i) => !seenIds.contains(i.id) && !missedIds.contains(i.id)).toList()..shuffle(rnd);
    final mastered = pool.where((i) => seenIds.contains(i.id) && !missedIds.contains(i.id)).toList()..shuffle(rnd);
    final ordered = [...missed, ...unseen, ...mastered];

    final scopeLabel = cluster != null
        ? (content.taxonomy.clusters[cluster]?.label ?? cluster)
        : category != null
            ? (content.taxonomy.categories[category] ?? category)
            : 'รวมทุกหมวด';

    _resetActiveDrillMetrics();
    activeSession = ExamSession(
      id: 'drill:${cluster ?? category ?? 'focus'}:${DateTime.now().millisecondsSinceEpoch}',
      title: 'โหมดฝึก • $scopeLabel',
      items: ordered.take(effectiveCount).toList(),
      mode: SessionMode.drill,
    )..start();
    setPracticeSubTab(1);
    return true;
  }

  /// Interleaved Practice: mixes A1/A2/A3 questions round-robin, prioritizing weak & unseen items.
  bool startInterleavedDrill({int? count}) {
    final effectiveCount = _resolveDrillCount(count);
    if (effectiveCount == null) return false;
    final seenIds = {for (final a in _attempts) a.itemId};
    final missedIds = {for (final m in _progress.mistakes()) m.id};
    final rnd = math.Random(DateTime.now().microsecondsSinceEpoch);

    List<Item> bucket(String cat) {
      final pool = content.active.where((i) => i.category == cat).toList();
      final missed = pool.where((i) => missedIds.contains(i.id)).toList()..shuffle(rnd);
      final unseen = pool.where((i) => !seenIds.contains(i.id) && !missedIds.contains(i.id)).toList()..shuffle(rnd);
      final rest = pool.where((i) => seenIds.contains(i.id) && !missedIds.contains(i.id)).toList()..shuffle(rnd);
      return [...missed, ...unseen, ...rest];
    }

    final buckets = [bucket('A1'), bucket('A2'), bucket('A3')];
    final out = <Item>[];
    var idx = 0;
    while (out.length < effectiveCount && buckets.any((b) => idx < b.length)) {
      for (final b in buckets) {
        if (idx < b.length && out.length < effectiveCount) out.add(b[idx]);
      }
      idx++;
    }

    _resetActiveDrillMetrics();
    activeSession = ExamSession(
      id: 'interleaved:${DateTime.now().millisecondsSinceEpoch}',
      title: 'ฝึกสลับ 3 หมวด',
      items: out,
      mode: SessionMode.drill,
    )..start();
    setPracticeSubTab(1);
    return true;
  }

  bool startCustomItemsDrill({required String title, required List<Item> items}) {
    final effectiveCount = _resolveDrillCount(items.length);
    if (effectiveCount == null) return false;
    final capped = items.take(effectiveCount).toList();
    if (capped.isEmpty) {
      return startConfiguredDrill();
    }
    _resetActiveDrillMetrics();
    activeSession = ExamSession(
      id: 'retry:${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      items: capped,
      mode: SessionMode.drill,
    )..start();
    setPracticeSubTab(1);
    return true;
  }

  void startDiagnostic() {
    final items = diagnosticItems(content, n: 10);
    _trackEvent('diagnostic_started');
    _resetActiveDrillMetrics();
    activeSession = ExamSession(
      id: 'diag:${DateTime.now().millisecondsSinceEpoch}',
      title: 'ทดสอบวัดระดับ',
      items: items.isNotEmpty ? items : content.active.toList(),
      mode: SessionMode.drill,
    )..start();
    setPracticeSubTab(1);
  }

  bool startMockExam({int count = 30}) {
    if (!hasExamPass && (count >= 100 || isMockQuotaExceeded)) {
      _trackEvent('free_mock_quota_blocked', params: {'count': count});
      return false;
    }
    final seenIds = {for (final a in _attempts) a.itemId};
    final items = mixedPaper(
      content,
      n: count,
      seed: DateTime.now().millisecondsSinceEpoch,
      seen: seenIds,
    );
    _trackEvent('mock_exam_started', params: {'count': count});
    final session = ExamSession(
      id: 'mock:$count:${DateTime.now().millisecondsSinceEpoch}',
      title: 'จำลอง e-Exam',
      items: items.isNotEmpty ? items : content.active.toList(),
      mode: SessionMode.exam,
      timeLimit: Duration(minutes: count >= 100 ? 180 : 55),
    )..start();
    pendingDraft = null;
    activeSession = session;
    _attachExamDraftSync(session);
    setPracticeSubTab(1);
    return true;
  }

  bool startMistakeReview() {
    final cap = _resolveDrillCount(_drillCountLimit);
    if (cap == null) return false;
    final misses = _progress.mistakeItems(n: cap);
    final items = misses.isNotEmpty ? misses : content.active.take(cap).toList();
    _resetActiveDrillMetrics();
    activeSession = ExamSession(
      id: 'mistake:${DateTime.now().millisecondsSinceEpoch}',
      title: 'ล้างตาข้อผิด',
      items: items,
      mode: SessionMode.drill,
    )..start();
    setPracticeSubTab(1);
    return true;
  }

  /// Cognitive Fluency drill targeting items previously answered correctly but slowly (>90s).
  bool startFluencyDrill({int? count}) {
    final effectiveCount = _resolveDrillCount(count);
    if (effectiveCount == null) return false;
    final slowIds = fluencyReport.slowCorrectItemIds.toSet();
    final slowItems = [
      for (final i in content.active)
        if (slowIds.contains(i.id)) i,
    ];
    final items =
        slowItems.isNotEmpty ? slowItems.take(effectiveCount).toList() : content.active.take(effectiveCount).toList();
    _trackEvent('fluency_drill_started', params: {'items': items.length});
    _resetActiveDrillMetrics();
    activeSession = ExamSession(
      id: 'fluency:${DateTime.now().millisecondsSinceEpoch}',
      title: 'ฝึกสปีดลด Time-Trap',
      items: items,
      mode: SessionMode.drill,
    )..start();
    setPracticeSubTab(1);
    return true;
  }

  /// Records a learner attempt immediately in memory & persists asynchronously
  /// so Drill feedback pop-ups never stall on network sync.
  Future<void> recordAttempt(Item item, String letter, {Confidence? confidence, int? seconds}) async {
    final ok = item.credits(letter);
    final isDrill = activeSession?.mode == SessionMode.drill;
    if (isDrill) {
      if (confidence != null) {
        _activeDrillConfidence[item.id] = confidence;
      }
      _activeDrillStreak = ok ? _activeDrillStreak + 1 : 0;
      if (_activeDrillStreak > _activeDrillMaxStreak) {
        _activeDrillMaxStreak = _activeDrillStreak;
      }
      if (_activeDrillStreak > _bestDrillStreak) {
        _bestDrillStreak = _activeDrillStreak;
        unawaited(_savePrefs());
      }
    }
    final attempt = Attempt(
      itemId: item.id,
      letter: letter,
      correct: ok,
      at: DateTime.now(),
      mode: activeSession?.mode.name ?? 'drill',
      confidence: confidence,
      seconds: seconds,
    );
    _attempts = [..._attempts, attempt];
    _rebuildProgress(emitToast: true);
    if (!ok) {
      final misId = item.misconceptions[letter] ?? item.misconceptions.values.firstOrNull;
      if (misId != null) {
        deck.answer(misId, Recall.again, DateTime.now());
        unawaited(store.saveMap('srs_cards', deck.toJson()));
      }
    }
    unawaited(store.saveAttempts(_attempts));
    notifyListeners();
  }

  /// Exits active Focus Quiz safely back to Hub (preserving Mock Exam draft if in progress).
  Future<void> exitActiveSession() async {
    final s = activeSession;
    if (s != null) {
      s.pause();
      if (s.mode == SessionMode.exam && !s.finished && s.answeredCount > 0) {
        pendingDraft = s;
        await store.saveDraft(s.toJson());
      }
    }
    _resetActiveDrillMetrics();
    activeSession = null;
    practiceSubTab = 0;
    notifyListeners();
  }

  /// Wraps up a Drill session cleanly, builds an actionable DrillSessionReport,
  /// and opens the full-page Drill Result screen (subTab 5) without polluting Mock Exam history.
  DrillSessionReport? finishDrillSession() {
    final s = activeSession;
    if (s == null) return null;
    final prevBest = _bestDrillStreak;
    s.finish();
    final report = DrillSessionReport.build(
      session: s,
      content: content,
      maxStreak: _activeDrillMaxStreak,
      previousBestStreak: prevBest,
      confidenceByItemId: Map<String, Confidence>.from(_activeDrillConfidence),
    );
    lastDrillReport = report;
    _resetActiveDrillMetrics();
    activeSession = null;
    practiceSubTab = report.answeredCount > 0 ? 5 : 0;
    _trackEvent('drill_finished', params: {
      'answered': report.answeredCount,
      'correct': report.correctCount,
      'maxStreak': report.maxStreak,
    });
    notifyListeners();
    return report;
  }

  Future<void> rateSrsCard(String misconceptionId, Recall recall) async {
    final now = DateTime.now();
    deck.answer(misconceptionId, recall, now);
    _srsReviewCount++;
    _lastSrsReviewDate = _dayKey(now);
    _rebuildProgress(emitToast: true);
    await store.saveMap('srs_cards', deck.toJson());
    await _savePrefs();
    notifyListeners();
  }

  Future<void> finishExamSession() async {
    final s = activeSession;
    if (s == null) return;
    s.finish();
    for (final item in s.scored) {
      final ans = s.answers[item.id];
      if (ans != null && s.mode == SessionMode.exam) {
        _attempts = [
          ..._attempts,
          Attempt(
            itemId: item.id,
            letter: ans,
            correct: item.credits(ans),
            at: DateTime.now(),
            mode: 'exam',
            seconds: s.seconds[item.id],
          ),
        ];
      }
    }
    final res = s.result();
    lastSession = s;
    lastResult = res;
    activeSession = null;
    pendingDraft = null;
    _results = [..._results, res];
    _rebuildProgress(emitToast: true);
    _trackEvent(
      s.id.startsWith('diag:') ? 'diagnostic_completed' : 'mock_exam_finished',
      params: {'scorePct': res.percent, 'total': res.total},
    );
    await store.saveAttempts(_attempts);
    await store.saveResults(_results);
    await store.saveDraft(null);
    setPracticeSubTab(4);
  }
}
