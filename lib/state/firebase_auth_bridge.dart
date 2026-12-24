import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'user_account.dart';

/// Thin Firebase Authentication bridge with graceful offline/test fallback.
class FirebaseAuthBridge {
  const FirebaseAuthBridge();

  bool get isReady => Firebase.apps.isNotEmpty;

  bool get isEmailVerified {
    if (!isReady) return true;
    return FirebaseAuth.instance.currentUser?.emailVerified ?? false;
  }

  bool get needsRecentLoginForDelete {
    if (!isReady) return false;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return false;
    final last = user.metadata.lastSignInTime;
    if (last == null) return false;
    return DateTime.now().difference(last) > const Duration(minutes: 4);
  }

  UserAccount? currentAccount() {
    if (!isReady) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return _fromFirebaseUser(user);
  }

  UserAccount _fromFirebaseUser(User user, {AuthProviderType? overrideProvider}) {
    final providerId = user.providerData.firstOrNull?.providerId ?? '';
    final provider = overrideProvider ??
        switch (providerId) {
          'google.com' => AuthProviderType.google,
          'apple.com' => AuthProviderType.apple,
          'password' => AuthProviderType.email,
          _ => user.isAnonymous ? AuthProviderType.guest : AuthProviderType.email,
        };
    return UserAccount(
      id: user.uid,
      displayName: (user.displayName?.trim().isNotEmpty ?? false)
          ? user.displayName!.trim()
          : (user.email?.split('@').first ?? 'ผู้สอบ ก.พ.'),
      email: user.email ?? (user.isAnonymous ? 'บัญชี Guest (Firebase Anonymous)' : ''),
      provider: provider,
      createdAt: user.metadata.creationTime ?? DateTime.now(),
    );
  }

  Future<UserAccount> signInWithEmail({
    required String email,
    required String password,
    String? displayName,
    required bool isSignUp,
  }) async {
    if (!isReady) {
      final clean = email.trim();
      return UserAccount(
        id: 'local_${DateTime.now().millisecondsSinceEpoch}',
        displayName: (displayName?.trim().isNotEmpty ?? false) ? displayName!.trim() : clean.split('@').first,
        email: clean,
        provider: AuthProviderType.email,
        createdAt: DateTime.now(),
      );
    }
    final auth = FirebaseAuth.instance;
    final current = auth.currentUser;
    UserCredential cred;
    if (isSignUp && current != null && current.isAnonymous) {
      final credential = EmailAuthProvider.credential(email: email.trim(), password: password);
      try {
        cred = await current.linkWithCredential(credential);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' || e.code == 'email-already-in-use') {
          cred = await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
        } else {
          rethrow;
        }
      }
    } else {
      cred = isSignUp
          ? await auth.createUserWithEmailAndPassword(email: email.trim(), password: password)
          : await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    }
    final user = cred.user!;
    if (isSignUp && displayName != null && displayName.trim().isNotEmpty) {
      await user.updateDisplayName(displayName.trim());
      await user.reload();
    }
    await (auth.currentUser ?? user).getIdToken(true);
    return _fromFirebaseUser(auth.currentUser ?? user, overrideProvider: AuthProviderType.email);
  }

  Future<UserAccount> signInWithProvider(AuthProviderType provider) async {
    if (!isReady) {
      final isApple = provider == AuthProviderType.apple;
      return UserAccount(
        id: '${provider.name}_${DateTime.now().millisecondsSinceEpoch}',
        displayName: isApple ? 'ผู้สอบ ก.พ. (Apple)' : 'ผู้สอบ ก.พ. (Google)',
        email: isApple ? 'apple.id@privaterelay.baigorpor.th' : 'learner@gmail.com',
        provider: provider,
        createdAt: DateTime.now(),
      );
    }
    final auth = FirebaseAuth.instance;
    final current = auth.currentUser;
    final authProvider = provider == AuthProviderType.apple ? AppleAuthProvider() : GoogleAuthProvider();
    UserCredential cred;
    if (current != null && current.isAnonymous) {
      try {
        cred = kIsWeb
            ? await current.linkWithPopup(authProvider)
            : await current.linkWithProvider(authProvider);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' ||
            e.code == 'email-already-in-use' ||
            e.code == 'provider-already-linked') {
          cred = kIsWeb
              ? await auth.signInWithPopup(authProvider)
              : await auth.signInWithProvider(authProvider);
        } else {
          rethrow;
        }
      }
    } else {
      cred = kIsWeb
          ? await auth.signInWithPopup(authProvider)
          : await auth.signInWithProvider(authProvider);
    }
    await cred.user?.getIdToken(true);
    return _fromFirebaseUser(cred.user!, overrideProvider: provider);
  }

  Future<UserAccount> signInAsGuest() async {
    if (!isReady) {
      return UserAccount(
        id: 'guest_local',
        displayName: 'ผู้สอบ ก.พ. (Guest)',
        email: 'บันทึกข้อมูลไว้ในเครื่องนี้',
        provider: AuthProviderType.guest,
        createdAt: DateTime.now(),
      );
    }
    final auth = FirebaseAuth.instance;
    final current = auth.currentUser;
    if (current != null) return _fromFirebaseUser(current);
    final cred = await auth.signInAnonymously();
    await cred.user?.getIdToken(true);
    return _fromFirebaseUser(cred.user!, overrideProvider: AuthProviderType.guest);
  }

  Future<void> updateDisplayName(String name) async {
    if (!isReady) return;
    await FirebaseAuth.instance.currentUser?.updateDisplayName(name.trim());
  }

  Future<void> sendEmailVerification() async {
    if (!isReady) return;
    await FirebaseAuth.instance.currentUser?.sendEmailVerification();
  }

  Future<UserAccount?> reloadUser() async {
    if (!isReady) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    await user.reload();
    return currentAccount();
  }

  Future<void> sendPasswordReset(String email) async {
    if (!isReady) return;
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> updatePassword(String newPassword, {String? currentPassword}) async {
    if (!isReady) return;
    if (currentPassword != null && currentPassword.isNotEmpty) {
      await reauthenticate(password: currentPassword);
    }
    await FirebaseAuth.instance.currentUser?.updatePassword(newPassword);
  }

  Future<void> reauthenticate({String? password, AuthProviderType? provider}) async {
    if (!isReady) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    if (password != null && password.isNotEmpty && user.email != null) {
      final cred = EmailAuthProvider.credential(email: user.email!, password: password);
      await user.reauthenticateWithCredential(cred);
      return;
    }
    if (provider == AuthProviderType.google || provider == AuthProviderType.apple) {
      final authProvider = provider == AuthProviderType.apple ? AppleAuthProvider() : GoogleAuthProvider();
      if (kIsWeb) {
        await user.reauthenticateWithPopup(authProvider);
      } else {
        await user.reauthenticateWithProvider(authProvider);
      }
    }
  }

  Future<void> signOut() async {
    if (!isReady) return;
    await FirebaseAuth.instance.signOut();
  }

  Future<String?> deleteCurrentUser() async {
    if (!isReady) return null;
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid;
    await user?.delete();
    return uid;
  }
}
