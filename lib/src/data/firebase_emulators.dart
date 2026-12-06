import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// Local development against the Firebase emulators, off unless the build
/// passes --dart-define=OUTALMA_EMULATORS=true. See docs/local-emulators.md.
const bool kUseFirebaseEmulators = bool.fromEnvironment('OUTALMA_EMULATORS');

/// Host the app reaches the emulators on. The iOS simulator shares the Mac's
/// network, so localhost works there; an Android emulator needs 10.0.2.2.
const String kFirebaseEmulatorHost = String.fromEnvironment(
  'OUTALMA_EMULATOR_HOST',
  defaultValue: 'localhost',
);

/// The project the emulators run under. A demo- id makes the emulators refuse
/// to reach any real Google service, so nothing typed locally can touch prod.
const String kEmulatorProjectId = 'demo-outalma';

const int kAuthEmulatorPort = 9099;
const int kFirestoreEmulatorPort = 8080;
const int kStorageEmulatorPort = 9199;
const int kFunctionsEmulatorPort = 5001;

/// The options to initialise Firebase with: the given ones in a normal build,
/// the same ones moved onto the demo project when the emulators are on, so a
/// real firebase_options.dart can never route an emulator build to prod.
/// A normal build refuses demo options: they reach no real backend, so the app
/// would start with no listings and no working sign-in.
FirebaseOptions firebaseOptionsFor(FirebaseOptions options) {
  if (!kUseFirebaseEmulators) {
    if (options.projectId.startsWith('demo-')) {
      throw StateError(
        'lib/firebase_options.dart targets ${options.projectId}: restore the '
        'production file or build with OUTALMA_EMULATORS=true.',
      );
    }
    return options;
  }
  return options.copyWith(
    projectId: kEmulatorProjectId,
    storageBucket: '$kEmulatorProjectId.appspot.com',
  );
}

/// Points every Firebase SDK the app uses at the emulators. Must run right
/// after Firebase.initializeApp and before any read, write or sign-in.
Future<void> connectFirebaseEmulators() async {
  if (!kUseFirebaseEmulators) return;
  const host = kFirebaseEmulatorHost;
  await FirebaseAuth.instance.useAuthEmulator(host, kAuthEmulatorPort);
  FirebaseFirestore.instance.useFirestoreEmulator(host, kFirestoreEmulatorPort);
  await FirebaseStorage.instance.useStorageEmulator(host, kStorageEmulatorPort);
  FirebaseFunctions.instance.useFunctionsEmulator(host, kFunctionsEmulatorPort);
  debugPrint('[emulators] Firebase connected to $host ($kEmulatorProjectId)');
  await _signInSeedAccount();
}

/// A seeded account to sign in at launch, so a simulator session survives hot
/// restarts without typing. Ignored outside emulator mode.
const String kEmulatorSignIn = String.fromEnvironment(
  'OUTALMA_EMULATOR_SIGN_IN',
);

/// Password of every seeded account (scripts/emulators/seed.js).
const String _kSeedPassword = 'Outalma2026!';

Future<void> _signInSeedAccount() async {
  if (kEmulatorSignIn.isEmpty) return;
  final auth = FirebaseAuth.instance;
  final current = auth.currentUser;
  if (current != null && current.email == kEmulatorSignIn) {
    // A reseed deletes the account behind a kept session.
    try {
      await current.reload();
      return;
    } on FirebaseAuthException {
      await auth.signOut();
    }
  }
  try {
    await auth.signInWithEmailAndPassword(
      email: kEmulatorSignIn,
      password: _kSeedPassword,
    );
  } on FirebaseAuthException catch (e) {
    debugPrint('[emulators] sign-in as $kEmulatorSignIn failed: ${e.code}');
  }
}

/// Base URL of the callable functions, for CallableFunctionClient which calls
/// them over plain HTTP instead of going through the Functions SDK.
String callableBaseUrl({required String projectId, required String region}) {
  if (kUseFirebaseEmulators) {
    return 'http://$kFirebaseEmulatorHost:$kFunctionsEmulatorPort/'
        '$kEmulatorProjectId/$region';
  }
  return 'https://$region-$projectId.cloudfunctions.net';
}
