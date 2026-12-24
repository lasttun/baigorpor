import 'dart:convert';

import 'package:material_ui/material_ui.dart';

/// Brand tokens read from a Design System `tokens.json`.
@immutable
class PrepTokens extends ThemeExtension<PrepTokens> {
  const PrepTokens({
    required this.colors,
    required this.radius,
    required this.sizes,
    required this.fontSans,
    required this.fontMono,
    required this.fontHand,
    this.fontFallback = const ['LINESeedLatin'],
    required this.brightness,
  });

  final Map<String, Color> colors;
  final Map<String, double> radius;
  final Map<String, double> sizes;
  final String fontSans;
  final String fontMono;
  final String fontHand;
  final List<String> fontFallback;
  final Brightness brightness;

  Color c(String name) => colors[name] ?? const Color(0xFFFF00FF);

  Color get ground => c('ground');
  Color get surface => c('surface');
  Color get sunken => c('surface-sunken');
  Color get line => c('line');
  Color get lineControl => c('line-control');
  Color get ink => c('ink');
  Color get inkMuted => c('ink-muted');
  Color get brand => c('brand');
  Color get onBrand => c('on-brand');
  Color get action => c('action');
  Color get onAction => c('on-action');
  Color get actionTint => c('action-tint');
  Color get pass => c('pass');
  Color get passTint => c('pass-tint');
  Color get flag => c('flag');
  Color get flagTint => c('flag-tint');
  Color get highlight => c('highlight');
  Color get onHighlight => c('on-highlight');
  Color get miss => c('miss');
  Color get missTint => c('miss-tint');
  Color get paper => c('paper');
  Color get paperDesk => c('paper-desk');
  Color get paperInk => c('paper-ink');
  Color get paperField => c('paper-field');
  Color get handInk => c('hand-ink');
  Color get stamp => c('stamp');
  Color get stampTint => colors['stamp-tint'] ?? c('flag-tint');

  double get rPaper => radius['radius-paper'] ?? 6;
  double get rSm => radius['radius-sm'] ?? 10;
  double get rMd => radius['radius-md'] ?? 14;
  double get rLg => radius['radius-lg'] ?? 20;
  double get targetMin => sizes['target-min'] ?? 44;
  double get choiceMin => sizes['choice-min'] ?? 54;

  static PrepTokens of(BuildContext context) => Theme.of(context).extension<PrepTokens>()!;

  static PrepTokens parse(String json, {required String themeId}) {
    final t = jsonDecode(json) as Map<String, dynamic>;
    final colors = <String, Color>{};
    for (final tok in (t['color'] as Map)['tokens'] as List) {
      final v = (tok as Map)['value'] as Map;
      final raw = (v[themeId] ?? v['light']) as String;
      colors[tok['name'] as String] = _parseColor(raw);
    }
    double px(Object? v) => double.tryParse('$v'.replaceAll('px', '')) ?? 0;
    Map<String, double> group(String name) => {
          for (final tok in ((t[name] as Map?)?['tokens'] as List? ?? const []))
            (tok as Map)['name'] as String: px(tok['value']),
        };
    final fam = ((t['type'] as Map?)?['families'] as Map?) ?? const {};
    String first(Object? v, String fallback) =>
        v == null ? fallback : '$v'.split(',').first.replaceAll('"', '').trim();
    return PrepTokens(
      colors: colors,
      radius: group('radius'),
      sizes: group('size'),
      fontSans: first(fam['sans'], 'LINESeedSansTH'),
      fontMono: first(fam['mono'], 'IBM Plex Mono'),
      fontHand: first(fam['hand'], 'Caveat'),
      fontFallback: const ['LINESeedLatin'],
      brightness: themeId == 'dark' ? Brightness.dark : Brightness.light,
    );
  }

  static Color _parseColor(String raw) {
    final s = raw.trim();
    if (s.startsWith('rgba(') || s.startsWith('rgb(')) {
      final nums = s.substring(s.indexOf('(') + 1, s.lastIndexOf(')')).split(',').map((e) => double.parse(e.trim())).toList();
      final a = nums.length >= 4 ? (nums[3] * 255).round().clamp(0, 255) : 255;
      return Color.fromARGB(a, nums[0].round(), nums[1].round(), nums[2].round());
    }
    final h = s.replaceAll('#', '');
    return Color(int.parse(h.length == 6 ? 'FF$h' : h, radix: 16));
  }

  @override
  PrepTokens copyWith({
    Map<String, Color>? colors,
    Map<String, double>? radius,
    Map<String, double>? sizes,
    String? fontSans,
    String? fontMono,
    String? fontHand,
    List<String>? fontFallback,
    Brightness? brightness,
  }) =>
      PrepTokens(
        colors: colors ?? this.colors,
        radius: radius ?? this.radius,
        sizes: sizes ?? this.sizes,
        fontSans: fontSans ?? this.fontSans,
        fontMono: fontMono ?? this.fontMono,
        fontHand: fontHand ?? this.fontHand,
        fontFallback: fontFallback ?? this.fontFallback,
        brightness: brightness ?? this.brightness,
      );

  @override
  PrepTokens lerp(ThemeExtension<PrepTokens>? other, double t) {
    if (other is! PrepTokens) return this;
    return PrepTokens(
      colors: {for (final k in colors.keys) k: Color.lerp(colors[k], other.colors[k], t)!},
      radius: radius,
      sizes: sizes,
      fontSans: fontSans,
      fontMono: fontMono,
      fontHand: fontHand,
      fontFallback: fontFallback,
      brightness: t < 0.5 ? brightness : other.brightness,
    );
  }
}

ThemeData prepTheme(PrepTokens k) {
  final scheme = ColorScheme(
    brightness: k.brightness,
    primary: k.action,
    onPrimary: k.onAction,
    secondary: k.brand,
    onSecondary: k.onBrand,
    error: k.miss,
    onError: k.surface,
    surface: k.surface,
    onSurface: k.ink,
  );
  TextStyle s(double size, double height, FontWeight w, [double ls = 0]) => TextStyle(
        fontFamily: k.fontSans,
        fontFamilyFallback: k.fontFallback,
        fontSize: size,
        height: height / size,
        fontWeight: w,
        letterSpacing: ls * size,
        color: k.ink,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: k.ground,
    fontFamily: k.fontSans,
    fontFamilyFallback: k.fontFallback,
    dividerColor: k.line,
    extensions: [k],
    textTheme: TextTheme(
      displaySmall: s(34, 42, FontWeight.w700, -0.02),
      headlineMedium: s(28, 36, FontWeight.w700, -0.02),
      headlineSmall: s(23, 32, FontWeight.w700, -0.01),
      titleLarge: s(21, 29, FontWeight.w600),
      titleMedium: s(18, 26, FontWeight.w600),
      titleSmall: s(16, 23, FontWeight.w600),
      bodyLarge: s(18, 28, FontWeight.w400),
      bodyMedium: s(16, 25, FontWeight.w400),
      bodySmall: s(14, 21, FontWeight.w400).copyWith(color: k.inkMuted),
      labelLarge: s(15.5, 21, FontWeight.w600),
      labelMedium: s(13.5, 19, FontWeight.w600),
      labelSmall: s(12, 16, FontWeight.w600, 0.03).copyWith(color: k.inkMuted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: k.action,
        foregroundColor: k.onAction,
        minimumSize: Size(k.targetMin, k.targetMin),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(k.rMd)),
        textStyle: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: k.ink,
        minimumSize: Size(k.targetMin, k.targetMin),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: BorderSide(color: k.lineControl),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(k.rMd)),
        textStyle: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: k.action,
        minimumSize: Size(k.targetMin, k.targetMin),
        textStyle: TextStyle(fontFamily: k.fontSans, fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    focusColor: k.actionTint,
  );
}
