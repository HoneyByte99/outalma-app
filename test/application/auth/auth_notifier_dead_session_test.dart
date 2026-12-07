// A Firebase session the app cannot use must not survive: otherwise the app
// shows a guest while Firebase still holds a user (seen after a prod cleanup).

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/domain/repositories/user_repository.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

class _MockUserRepository extends Mock implements UserRepository {}

class _FakeAppUser extends Fake implements AppUser {}

void main() {
  setUpAll(() => registerFallbackValue(_FakeAppUser()));

  late _MockFirebaseAuth auth;
  late _MockUser user;
  late _MockUserRepository repo;
  late StreamController<User?> changes;

  setUp(() {
    changes = StreamController<User?>.broadcast();
    auth = _MockFirebaseAuth();
    user = _MockUser();
    repo = _MockUserRepository();
    when(() => auth.authStateChanges()).thenAnswer((_) => changes.stream);
    when(() => auth.signOut()).thenAnswer((_) async {});
    when(() => user.uid).thenReturn('gone');
    when(() => user.email).thenReturn('gone@test.example');
    when(() => user.displayName).thenReturn(null);
    when(() => repo.upsert(any())).thenAnswer((_) async {});
  });

  tearDown(() => changes.close());

  Future<AuthState> resolve() async {
    final c = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        userRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);
    final first = c.read(authNotifierProvider.future);
    changes.add(user);
    return first;
  }

  test('a deleted account is signed out, no profile is recreated', () async {
    when(() => repo.getById('gone')).thenAnswer((_) async => null);
    when(
      () => user.reload(),
    ).thenThrow(FirebaseAuthException(code: 'user-not-found'));

    expect(await resolve(), isA<AuthUnauthenticated>());
    verify(() => auth.signOut()).called(1);
    verifyNever(() => repo.upsert(any()));
  });

  test('offline, a missing profile is still created as before', () async {
    when(() => repo.getById('gone')).thenAnswer((_) async => null);
    when(
      () => user.reload(),
    ).thenThrow(FirebaseAuthException(code: 'network-request-failed'));

    expect(await resolve(), isA<AuthAuthenticated>());
    verifyNever(() => auth.signOut());
    verify(() => repo.upsert(any())).called(1);
  });

  test('a profile the rules refuse ends the session too', () async {
    when(() => repo.getById('gone')).thenThrow(
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
    );

    expect(await resolve(), isA<AuthUnauthenticated>());
    verify(() => auth.signOut()).called(1);
  });
}
