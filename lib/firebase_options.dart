import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Generated Firebase options for the `baigorpor` Firebase project.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return ios;
      case TargetPlatform.android:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyACYxUuRamDaGyS9iwXcAmo4Z_9f_fH4E4',
    appId: '1:268315607901:web:4a489b03414b4e05a11eb4',
    messagingSenderId: '268315607901',
    projectId: 'baigorpor',
    authDomain: 'baigorpor.firebaseapp.com',
    storageBucket: 'baigorpor.firebasestorage.app',
    measurementId: 'G-JVSPRM4BGQ',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyALHGAhCwY04ZNOeW3AFQdB_b5DJA1Nplk',
    appId: '1:268315607901:ios:a2b2d33470e5d25aa11eb4',
    messagingSenderId: '268315607901',
    projectId: 'baigorpor',
    storageBucket: 'baigorpor.firebasestorage.app',
    iosClientId: '268315607901-j5j8g602o1nu75cnvmla6k61q4vvq2bv.apps.googleusercontent.com',
    iosBundleId: 'com.baigorpor.app',
  );
}
