import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/app/router.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';

void main() {
  final signedIn = AuthAuthenticated(
    AppUser(
      id: 'u',
      displayName: 'U',
      email: 'u@test.com',
      country: 'SN',
      activeMode: ActiveMode.client,
      createdAt: DateTime(2024, 1, 1),
    ),
  );

  test('a first-time visitor sees the onboarding', () {
    expect(
      needsOnboarding(onboardingDone: false, auth: const AuthUnauthenticated()),
      isTrue,
    );
  });

  test('a signed-in account never replays it, even after a reinstall', () {
    expect(needsOnboarding(onboardingDone: false, auth: signedIn), isFalse);
  });

  test('once done, nobody sees it again', () {
    expect(
      needsOnboarding(onboardingDone: true, auth: const AuthUnauthenticated()),
      isFalse,
    );
  });
}
