import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/data/firebase_emulators.dart';

// A normal build (no OUTALMA_EMULATORS define) must keep every prod endpoint.
void main() {
  test('emulators are off without the dart-define', () {
    expect(kUseFirebaseEmulators, isFalse);
  });

  test('no seed account is signed in without the dart-define', () {
    expect(kEmulatorSignIn, isEmpty);
  });

  test('callables go to the real Cloud Functions host', () {
    expect(
      callableBaseUrl(projectId: 'outalmaservice-d1e59', region: 'us-central1'),
      'https://us-central1-outalmaservice-d1e59.cloudfunctions.net',
    );
  });

  test('Firebase options are left untouched', () {
    const options = FirebaseOptions(
      apiKey: 'k',
      appId: '1:1:ios:1',
      messagingSenderId: '1',
      projectId: 'outalmaservice-d1e59',
    );
    expect(firebaseOptionsFor(options), same(options));
  });

  test('a normal build refuses demo options', () {
    const options = FirebaseOptions(
      apiKey: 'k',
      appId: '1:1:ios:1',
      messagingSenderId: '1',
      projectId: 'demo-outalma',
    );
    expect(() => firebaseOptionsFor(options), throwsStateError);
  });
}
