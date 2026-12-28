import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepkit/prepkit.dart';

import 'brand.dart';
import 'firebase_options.dart';
import 'state/app_state.dart';
import 'state/cloud_progress_store.dart';
import 'ui/screens/auth_screen.dart';
import 'ui/shell_screen.dart';
import 'ui/widgets/force_update_guard.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load local design tokens & question bank in parallel with Firebase init
  // so startup avoids waiting sequentially across independent I/O operations.
  final tokensFuture = rootBundle.loadString(Brand.tokensAsset);
  final bundleFuture = ContentBundle.load(rootBundle);
  final firebaseFuture = Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final results = await Future.wait<Object>([tokensFuture, bundleFuture, firebaseFuture]);
  final tokensJson = results[0] as String;
  final bundle = results[1] as ContentBundle;

  if (Brand.useFirebaseEmulators) {
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);
    FirebaseFunctions.instanceFor(region: 'asia-southeast1')
        .useFunctionsEmulator('127.0.0.1', 5001);
  } else if (kIsWeb && Brand.recaptchaSiteKey.isNotEmpty) {
    unawaited(
      FirebaseAppCheck.instance
          .activate(providerWeb: ReCaptchaV3Provider(Brand.recaptchaSiteKey))
          .catchError((Object _) {}),
    );
  } else if (!kIsWeb) {
    unawaited(
      FirebaseAppCheck.instance.activate().catchError((Object _) {}),
    );
  }

  final state = await AppState.load(bundle, CloudProgressStore());
  if (kIsWeb && Uri.base.queryParameters['payment'] == 'success' && state.isSignedIn) {
    await state.refreshEntitlement();
  }
  if (kIsWeb) {
    state.applyDeepLinkUri(Uri.base);
  }
  runApp(BaigorporApp(state: state, tokensJson: tokensJson));
}

class BaigorporApp extends StatelessWidget {
  const BaigorporApp({super.key, required this.state, required this.tokensJson});
  final AppState state;
  final String tokensJson;

  @override
  Widget build(BuildContext context) {
    final lightBase = PrepTokens.parse(tokensJson, themeId: 'light');
    final darkBase = PrepTokens.parse(tokensJson, themeId: 'dark');

    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final fontSans = state.activeFontFamily;
        final fallback = state.useLoopedFont
            ? const ['ChulabhornLikitDisplay', Brand.latinFontFallback]
            : const [Brand.latinFontFallback];
        final light = prepTheme(lightBase.copyWith(fontSans: fontSans, fontFallback: fallback));
        final dark = prepTheme(darkBase.copyWith(fontSans: fontSans, fontFallback: fallback));
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: '${Brand.appName} (${Brand.thaiName})',
          theme: light,
          darkTheme: dark,
          themeMode: state.themeMode,
          builder: (context, child) {
            final safeChild = child ?? const SizedBox.shrink();
            if (!kIsWeb) return safeChild;
            final mq = MediaQuery.of(context);
            if (mq.size.width < 768) return safeChild;
            final baseFactor = mq.textScaler.scale(100.0) / 100.0;
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear((baseFactor * 1.07).clamp(1.0, 1.6)),
              ),
              child: safeChild,
            );
          },
          home: ForceUpdateGuard(
            child: state.hasEnteredApp ? ShellScreen(state: state) : AuthScreen(state: state),
          ),
        );
      },
    );
  }
}
