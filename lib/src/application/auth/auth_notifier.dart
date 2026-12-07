import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/auth/otp_request_error.dart';
import '../../domain/enums/active_mode.dart';
import '../../domain/enums/gender.dart';
import '../../domain/models/app_user.dart';
import 'auth_providers.dart';
import 'auth_state.dart';
import 'phone_otp_port.dart';

// ---------------------------------------------------------------------------
// Email verification link - round-trip target after the user clicks the
// "Verify your email" link sent by Firebase Auth.
// ---------------------------------------------------------------------------

/// Bundle identifiers used to deep-link back to the installed Outalma app
/// via Universal Links / App Links.
const _iosBundleId = 'com.honeybyte.outalmaApp';
const _androidPackage = 'com.honeybyte.outalma_app';

/// Continue URL - must point at a domain listed in the project's Firebase
/// Authentication "Authorized domains" list and in the iOS Associated
/// Domains / Android intent filters.
const _emailVerifyContinueUrl =
    'https://outalmaservice-d1e59.firebaseapp.com/__/auth/links';

/// Thrown when a phone number is already associated with another account.
class PhoneTakenException implements Exception {
  @override
  String toString() => 'PhoneTakenException: phone number already in use';
}

/// Thrown when the user typed an invalid OTP code or the code has expired.
class InvalidOtpException implements Exception {
  @override
  String toString() => 'InvalidOtpException: invalid or expired code';
}

/// Thrown when a sensitive change needs the account proved again first.
class RecentLoginRequiredException implements Exception {
  @override
  String toString() => 'RecentLoginRequiredException';
}

/// Thrown when the new phone number is the one already on the account.
class SamePhoneException implements Exception {
  @override
  String toString() => 'SamePhoneException';
}

/// How recent a sign-in must be for a sensitive change. One minute under the
/// server's ten, so a check that passes here still passes there.
const recentLoginWindow = Duration(minutes: 9);

/// Result of [AuthNotifier.phoneSignInWithOtp].
class PhoneSignInResult {
  const PhoneSignInResult({
    required this.signedIn,
    this.phoneE164,
    this.signUpTicket,
  });

  /// `true` when the OTP matched an existing Outalma account and the client
  /// is now authenticated. `false` when the phone has no account yet - the
  /// caller should redirect to the sign-up flow.
  final bool signedIn;

  /// For a new number: the canonical number and the server's proof that it
  /// was just verified, so sign-up finishes without a second SMS.
  final String? phoneE164;
  final String? signUpTicket;

  bool get isNewUser => !signedIn;
}

/// A number verified on the sign-in screen that has no account yet, handed to
/// the sign-up screen so it does not ask for the number and a code again.
class VerifiedPhone {
  const VerifiedPhone({required this.phoneE164, required this.signUpTicket});
  final String phoneE164;
  final String signUpTicket;
}

class AuthNotifier extends AsyncNotifier<AuthState> {
  // ignore: cancel_subscriptions - cancelled via ref.onDispose(_authSub.cancel) below.
  late StreamSubscription<User?> _authSub;

  /// Bumped by email sign-up when it publishes the user it just wrote, which
  /// is fresher than anything an in-flight [_resolveState] could return.
  /// switchMode, updateProfile and setProfileImage do NOT bump it: they never
  /// race the listener, because authStateChanges does not fire for them. The auth listener
  /// only applies its result if no such publication happened meanwhile.
  ///
  /// Needed by email sign-up: `createUserWithEmailAndPassword` fires
  /// `authStateChanges` before the real document is written, so the listener
  /// resolves a minimal user (empty name, no gender). Without this guard that
  /// stale user either stays in state, or overwrites the real one if the
  /// listener resolves last, and the profile only shows after a restart.
  int _stateEpoch = 0;

  @override
  Future<AuthState> build() async {
    final auth = ref.read(firebaseAuthProvider);
    final completer = Completer<AuthState>();

    _authSub = auth.authStateChanges().listen((firebaseUser) async {
      final epoch = _stateEpoch;
      final next = await _resolveState(firebaseUser);
      if (!completer.isCompleted) {
        completer.complete(next);
      } else if (epoch == _stateEpoch) {
        state = AsyncData(next);
      }
      // Otherwise an explicit write (sign-up) published a fresher user while
      // this resolution was in flight: dropping the stale result is the point.
    });

    ref.onDispose(_authSub.cancel);

    return completer.future;
  }

  Future<AuthState> _resolveState(User? firebaseUser) async {
    if (firebaseUser == null) return const AuthUnauthenticated();

    final userRepo = ref.read(userRepositoryProvider);

    try {
      // Retry transient read failures (network blips) before giving up, so a
      // momentary Firestore error does not force an authenticated user back to
      // the sign-in screen.
      AppUser? appUser;
      Object? lastError;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          appUser = await userRepo.getById(firebaseUser.uid);
          lastError = null;
          break;
        } catch (e) {
          lastError = e;
          if (attempt < 2) {
            await Future<void>.delayed(
              Duration(milliseconds: 300 * (attempt + 1)),
            );
          }
        }
      }
      if (lastError != null) throw lastError;
      if (appUser == null && await _sessionIsGone(firebaseUser)) {
        await ref.read(firebaseAuthProvider).signOut();
        return const AuthUnauthenticated();
      }
      if (appUser == null) {
        // Defensive: phone signups and email magic-link signups both create
        // the Firestore user doc through dedicated paths (Cloud Function or
        // [completeEmailMagicLink]). If we still end up here, write a minimal
        // doc WITHOUT `phoneE164` - the Firestore rule blocks client writes
        // to that field (security review C1).
        appUser = AppUser(
          id: firebaseUser.uid,
          displayName: firebaseUser.displayName ?? '',
          email: firebaseUser.email ?? '',
          country: 'FR',
          activeMode: ActiveMode.client,
          createdAt: DateTime.now(),
        );
        await userRepo.upsert(appUser);
      }

      return AuthAuthenticated(appUser);
    } catch (e, st) {
      debugPrint('[AuthNotifier] _resolveState error: $e\n$st');
      // A profile the rules refuse will not load on a retry either: drop the
      // session too, so Firebase and the app agree that nobody is signed in.
      if (e is FirebaseException && e.code == 'permission-denied') {
        await ref.read(firebaseAuthProvider).signOut();
      }
      return const AuthUnauthenticated();
    }
  }

  /// True when the server no longer knows this session's account (deleted or
  /// disabled). A network failure is not proof of anything: false.
  Future<bool> _sessionIsGone(User firebaseUser) async {
    try {
      await firebaseUser.reload();
      return false;
    } on FirebaseAuthException catch (e) {
      return const {
        'user-not-found',
        'user-disabled',
        'user-token-expired',
        'invalid-user-token',
      }.contains(e.code);
    } catch (_) {
      return false;
    }
  }

  Future<void> signOut() async {
    // Clear this device's push token from the user doc BEFORE signing out.
    // Otherwise the phone keeps receiving the previous account's notifications,
    // and if another account signs in on the same device both accounts point
    // their pushToken at it - a confidentiality leak (someone else's chat
    // previews on the lock screen). Best-effort: never block sign-out.
    final auth = ref.read(firebaseAuthProvider);
    final uid = auth.currentUser?.uid;
    if (uid != null) {
      try {
        await ref.read(firestoreProvider).collection('users').doc(uid).set({
          'pushToken': FieldValue.delete(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[AuthNotifier] failed to clear pushToken on signOut: $e');
      }
    }
    await auth.signOut();
  }

  /// Permanently deletes the current user's account and personal data via a
  /// server-authoritative Cloud Function, then signs out locally.
  /// Required by App Store 5.1.1(v) and Google Play.
  Future<void> deleteAccount() async {
    await ref.read(callableClientProvider).call('deleteMyAccount');
    await ref.read(firebaseAuthProvider).signOut();
  }

  /// Returns the caller's personal data (RGPD portability) as a JSON-able map.
  Future<Map<String, dynamic>> exportMyData() async {
    return ref.read(callableClientProvider).call('exportMyData');
  }

  // ---------------------------------------------------------------------------
  // Phone authentication via OTP - production flow (Twilio Verify backend)
  // All flows are server-authoritative through Cloud Functions.
  // ---------------------------------------------------------------------------

  /// Sends an OTP to [phoneE164] via Twilio, and returns the delay before a
  /// resend would be accepted.
  ///
  /// The channel is forced to SMS server-side, so there is nothing to pass.
  /// Throws [OtpRequestError] and nothing else: the server guard is a rate
  /// limit with several distinct refusals, and the caller has to tell them
  /// apart to say anything useful ("wait 60 s" and "this country is not
  /// served" are not the same sentence).
  Future<OtpRequestOutcome> requestPhoneOtp(String phoneE164) {
    return ref.read(phoneOtpPortProvider).request(phoneE164);
  }

  /// Verifies [code] and signs in the existing Outalma account behind
  /// [phoneE164]. Returns a [PhoneSignInResult] indicating whether the
  /// account exists.
  ///
  /// On success, [authStateChanges] fires and [_resolveState] runs.
  /// Throws [InvalidOtpException] when the code is wrong/expired.
  Future<PhoneSignInResult> phoneSignInWithOtp(
    String phoneE164,
    String code,
  ) async {
    try {
      final result = await ref
          .read(callableClientProvider)
          .call(
            'verifyPhoneOtpAndSignIn',
            data: {'phone': phoneE164, 'code': code},
          );

      final newUser = result['newUser'] == true;
      if (newUser) {
        return PhoneSignInResult(
          signedIn: false,
          phoneE164: result['phoneE164'] as String?,
          signUpTicket: result['signUpTicket'] as String?,
        );
      }

      final token = result['customToken'] as String?;
      if (token == null) {
        throw StateError('verifyPhoneOtpAndSignIn returned no customToken');
      }
      await ref.read(firebaseAuthProvider).signInWithCustomToken(token);
      return const PhoneSignInResult(signedIn: true);
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'permission-denied') throw InvalidOtpException();
      rethrow;
    }
  }

  /// Verifies [code], or the [signUpTicket] from the sign-in screen, and creates
  /// a new account for [phoneE164]. A number that already has an account is
  /// signed in to it.
  ///
  /// On success, [authStateChanges] fires and [_resolveState] runs.
  /// Throws [InvalidOtpException] when the code or ticket is wrong/expired.
  Future<void> phoneSignUpWithOtp({
    required String phoneE164,
    String? code,
    String? signUpTicket,
    required String displayName,
    required String country,
    required Gender gender,
  }) async {
    try {
      final result = await ref
          .read(callableClientProvider)
          .call(
            'verifyPhoneOtpAndSignUp',
            data: {
              'phone': phoneE164,
              if (signUpTicket != null)
                'signUpTicket': signUpTicket
              else
                'code': code,
              'displayName': displayName,
              'country': country,
              // The account document is written server-side on this path, so the
              // declared gender has to travel with the call: there is no client
              // write afterwards that could carry it.
              'gender': gender.name,
            },
          );

      final token = result['customToken'] as String?;
      if (token == null) {
        throw StateError('verifyPhoneOtpAndSignUp returned no customToken');
      }
      await ref.read(firebaseAuthProvider).signInWithCustomToken(token);
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'permission-denied') throw InvalidOtpException();
      if (e.code == 'already-exists') throw PhoneTakenException();
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Profile mutations
  // ---------------------------------------------------------------------------

  /// Switches the active mode for the current user.
  Future<void> switchMode(ActiveMode mode) async {
    final current = state.valueOrNull;
    if (current is! AuthAuthenticated) return;

    final updated = current.user.copyWith(activeMode: mode);
    state = AsyncData(AuthAuthenticated(updated));

    try {
      await ref.read(userRepositoryProvider).upsert(updated);
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }

  /// Updates the name and the country. **Phone number is intentionally not
  /// editable here** - changing the phone requires re-verification via OTP
  /// and is handled by a dedicated flow (TBD).
  ///
  /// It does NOT take a photoPath, and that is load bearing rather than an
  /// omission. The parameter existed and was removed when the avatar picker
  /// shipped: this method cannot express an erasure, so setting a photo here
  /// would leave any previously chosen `avatarId` on the document, both would
  /// be published by the projection, and the display cascade (photo first)
  /// would hide the inconsistency with a green suite. Every profile-image
  /// change goes through [setProfileImage], which writes the two fields
  /// together because they are mutually exclusive.
  Future<void> updateProfile({
    required String displayName,
    String? country,
  }) async {
    final current = state.valueOrNull;
    if (current is! AuthAuthenticated) return;

    final updated = current.user.copyWith(
      displayName: displayName,
      country: country ?? current.user.country,
    );

    state = AsyncData(AuthAuthenticated(updated));

    try {
      await ref.read(userRepositoryProvider).upsert(updated);
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Phone change and re-authentication
  // ---------------------------------------------------------------------------

  /// Whether the session is too old for a sensitive change.
  Future<bool> needsRecentLogin() async {
    final user = ref.read(firebaseAuthProvider).currentUser;
    if (user == null) return true;
    final authTime = (await user.getIdTokenResult()).authTime;
    return authTime == null ||
        DateTime.now().difference(authTime) > recentLoginWindow;
  }

  /// Whether the account can prove itself with a password.
  bool get hasPasswordSignIn =>
      ref
          .read(firebaseAuthProvider)
          .currentUser
          ?.providerData
          .any((p) => p.providerId == 'password') ??
      false;

  /// Proves the account again with its password.
  Future<void> reauthenticateWithPassword(String password) async {
    final user = ref.read(firebaseAuthProvider).currentUser;
    final email = user?.email;
    if (user == null || email == null) throw StateError('No email account');
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
    // A fresh ID token carries the new auth_time to the server.
    await user.getIdToken(true);
  }

  /// Adds or replaces the account's phone number, after a code sent to it.
  ///
  /// Throws [RecentLoginRequiredException], [InvalidOtpException],
  /// [PhoneTakenException] or [SamePhoneException].
  Future<void> changeMyPhone(String phoneE164, String code) async {
    final current = state.valueOrNull;
    try {
      final result = await ref
          .read(callableClientProvider)
          .call('changeMyPhone', data: {'phone': phoneE164, 'code': code});
      final saved = result['phoneE164'] as String? ?? phoneE164;
      if (current is AuthAuthenticated) {
        state = AsyncData(
          AuthAuthenticated(current.user.copyWith(phoneE164: saved)),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      final reason = (e.details is Map) ? (e.details as Map)['code'] : null;
      if (reason == 'requires-recent-login') {
        throw RecentLoginRequiredException();
      }
      if (reason == 'phone-taken' || e.code == 'already-exists') {
        throw PhoneTakenException();
      }
      if (reason == 'same-phone') throw SamePhoneException();
      if (e.code == 'permission-denied') throw InvalidOtpException();
      rethrow;
    }
  }

  /// Sets what shows as the profile image: an imported photo, an illustrated
  /// avatar from the catalogue, or neither.
  ///
  /// The three are MUTUALLY EXCLUSIVE, which is why one method writes both
  /// fields instead of two methods writing one each. Passing a photo clears
  /// the avatar, passing an avatar clears the photo, passing neither returns
  /// the user to their initials. Without that, choosing an avatar while a
  /// photo is on file would be a silent no-op: the display order is photo,
  /// then avatar, then initials, so the new avatar would never show.
  ///
  /// Deliberately NOT part of [updateProfile]. That method takes a required
  /// displayName and is called from the profile form; grafting an image
  /// concern onto it would make two unrelated callers share a signature. More
  /// importantly, [updateProfile] merge-writes the whole user, and this one
  /// must be able to ERASE.
  Future<void> setProfileImage({String? photoPath, String? avatarId}) async {
    final current = state.valueOrNull;
    if (current is! AuthAuthenticated) return;
    final user = current.user;

    // Built through the full constructor rather than copyWith on purpose: the
    // house idiom `x ?? this.x` means "keep", so copyWith cannot express a
    // passage to null. Every other field is carried across by hand, and a test
    // asserts each one, because the compiler only protects the six required
    // parameters and dropping `phoneE164` here would blank the phone number
    // on the profile page until the next restart.
    final updated = AppUser(
      id: user.id,
      displayName: user.displayName,
      email: user.email,
      country: user.country,
      activeMode: user.activeMode,
      createdAt: user.createdAt,
      phoneE164: user.phoneE164,
      pushToken: user.pushToken,
      termsAcceptedAt: user.termsAcceptedAt,
      gender: user.gender,
      photoPath: photoPath,
      avatarId: avatarId,
    );

    state = AsyncData(AuthAuthenticated(updated));

    try {
      // The targeted write, not `upsert`: it removes the key of whichever
      // field is null instead of setting it to null, and it touches nothing
      // else on the document, so a stale in-memory copy cannot clobber a
      // pushToken or a name another device just wrote.
      await ref
          .read(userRepositoryProvider)
          .setProfileImage(
            userId: user.id,
            photoPath: photoPath,
            avatarId: avatarId,
          );
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Email authentication - password-based with one-time email verification
  // ---------------------------------------------------------------------------
  //
  // Sign-up: create Firebase Auth account with email+password, write Firestore
  // user doc, then send a verification email. The user is signed in
  // immediately but `firebaseUser.emailVerified` stays `false` until they
  // click the link in their inbox.
  //
  // Sign-in: standard `signInWithEmailAndPassword`. Optional "forgot password"
  // sends a reset link.
  //
  // The verification link round-trips through Firebase's action handler and
  // back into the app via Universal Links / App Links - handled in
  // [completeEmailVerification].

  /// Creates a new account via email + password, then sends a one-time email
  /// verification link to the new mailbox. The user is signed in on success
  /// regardless of whether the email is verified yet.
  Future<void> signUpWithEmailPassword({
    required String displayName,
    required String email,
    required String password,
    required Gender gender,
    String country = 'FR',
  }) async {
    final auth = ref.read(firebaseAuthProvider);
    final credential = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('createUserWithEmailAndPassword returned no user');
    }

    // Set displayName on the Firebase Auth user first so the auth listener
    // (in [_resolveState]) can pick it up if it runs before our upsert.
    try {
      await user.updateDisplayName(displayName);
    } catch (e) {
      debugPrint('[AuthNotifier] updateDisplayName failed: $e');
    }

    // Explicitly create the Firestore user doc. Read any doc the auth listener
    // may have created in the meantime so we preserve `createdAt`. The rules
    // do not check it (the Timestamp round trip loses precision), so this is
    // for data accuracy, not to satisfy a rule.
    final repo = ref.read(userRepositoryProvider);
    final existing = await repo.getById(user.uid);
    final appUser = AppUser(
      id: user.uid,
      displayName: displayName,
      email: email,
      country: existing?.country ?? country,
      activeMode: existing?.activeMode ?? ActiveMode.client,
      createdAt: existing?.createdAt ?? DateTime.now(),
      // Consent proof - the sign-up screen gates submission on acceptance.
      termsAcceptedAt: existing?.termsAcceptedAt ?? DateTime.now(),
      // Declared, mandatory, and never re-derived: the sign-up screen gates
      // submission on it exactly as it does on consent.
      gender: gender,
    );
    await repo.upsert(appUser);

    // The auth listener already resolved (or is still resolving) the minimal
    // user it built before this document existed. Publish the real one and
    // invalidate that in-flight resolution, see [_stateEpoch].
    _stateEpoch++;
    state = AsyncData(AuthAuthenticated(appUser));

    // Send the verification mail. Failures here do NOT abort sign-up - the
    // user is already in. UI can offer "Resend" via [resendVerificationEmail].
    try {
      await user.sendEmailVerification(
        ActionCodeSettings(
          url: _emailVerifyContinueUrl,
          handleCodeInApp: true,
          iOSBundleId: _iosBundleId,
          androidPackageName: _androidPackage,
          androidInstallApp: true,
          androidMinimumVersion: '21',
        ),
      );
    } catch (e) {
      debugPrint('[AuthNotifier] sendEmailVerification failed: $e');
    }
  }

  /// Signs the user in via email + password. No magic link involved.
  Future<void> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    await ref
        .read(firebaseAuthProvider)
        .signInWithEmailAndPassword(email: email, password: password);
  }

  /// Re-sends the verification email to the currently signed-in user.
  /// Useful when the user closed the original mail or wants a fresh link.
  Future<void> resendVerificationEmail() async {
    final user = ref.read(firebaseAuthProvider).currentUser;
    if (user == null) return;
    await user.sendEmailVerification(
      ActionCodeSettings(
        url: _emailVerifyContinueUrl,
        handleCodeInApp: true,
        iOSBundleId: _iosBundleId,
        androidPackageName: _androidPackage,
        androidInstallApp: true,
        androidMinimumVersion: '21',
      ),
    );
  }

  /// Applies the verification oobCode embedded in a Universal Link the user
  /// clicked from their inbox. Returns `true` if the address was verified.
  ///
  /// The caller (deep-link handler in [OutalmaServiceApp]) is expected to
  /// pass the raw `oobCode` extracted from the URI query parameters.
  Future<bool> completeEmailVerification(String oobCode) async {
    final auth = ref.read(firebaseAuthProvider);
    try {
      await auth.applyActionCode(oobCode);
      await auth.currentUser?.reload();
      // Refresh state so the UI sees `emailVerified: true`.
      state = AsyncData(await _resolveState(auth.currentUser));
      return true;
    } catch (e) {
      debugPrint('[AuthNotifier] applyActionCode failed: $e');
      return false;
    }
  }
}
