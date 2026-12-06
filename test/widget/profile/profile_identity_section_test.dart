// Widget tests for the provider-only "Identity verification" block on the
// ProfilePage. The block must (1) appear only in provider mode and (2) read the
// connected provider's identity trust state, mapping it to the right label.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/application/identity/identity_verification_providers.dart';
import 'package:outalma_app/src/application/review/review_providers.dart';
import 'package:outalma_app/src/application/theme/theme_provider.dart';
import 'package:outalma_app/src/application/user/user_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/enums/identity_status.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/domain/models/identity_verification_record.dart';
import 'package:outalma_app/src/features/profile/profile_page.dart';

class _FakeAuthNotifier extends AuthNotifier {
  @override
  Future<AuthState> build() async => AuthAuthenticated(
    AppUser(
      id: 'user_1',
      displayName: 'Alice Martin',
      email: 'alice@test.com',
      country: 'SN',
      activeMode: ActiveMode.provider,
      createdAt: DateTime(2024, 1, 1),
    ),
  );
}

class _FakeThemeNotifier extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.light;
}

Widget _wrap({
  required ActiveMode mode,
  required IdentityStatus? status,
}) => ProviderScope(
  overrides: [
    authNotifierProvider.overrideWith(() => _FakeAuthNotifier()),
    activeModeProvider.overrideWith((_) => mode),
    themeModeProvider.overrideWith(_FakeThemeNotifier.new),
    reviewsForUserProvider('user_1').overrideWith((_) => Stream.value([])),
    // The own-profile card now reads the private file (M7), so a null record is
    // "no file" and a status drives the label.
    myIdentityVerificationProvider.overrideWith(
      (_) => Stream.value(
        status == null
            ? null
            : IdentityVerificationRecord(
                status: status,
                attempt: 1,
                priority: false,
              ),
      ),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const ProfilePage(),
  ),
);

void main() {
  group('ProfilePage identity verification block', () {
    testWidgets('hidden in client mode', (tester) async {
      await tester.pumpWidget(
        _wrap(mode: ActiveMode.client, status: IdentityStatus.approved),
      );
      await tester.pump();
      await tester.pump();
      // Section label is uppercased by _SectionLabel.
      expect(find.text('IDENTITY VERIFICATION'), findsNothing);
      // The verified label must not surface in client mode.
      expect(find.text('Verified profile'), findsNothing);
    });

    testWidgets('shown in provider mode, not verified state', (tester) async {
      await tester.pumpWidget(_wrap(mode: ActiveMode.provider, status: null));
      await tester.pump();
      await tester.pump();
      expect(find.text('IDENTITY VERIFICATION'), findsOneWidget);
      // Null state collapses to the neutral "verify" affordance (fail-closed).
      expect(find.text('Verify my identity'), findsOneWidget);
    });

    testWidgets('provider mode, pending state', (tester) async {
      await tester.pumpWidget(
        _wrap(mode: ActiveMode.provider, status: IdentityStatus.pending),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('IDENTITY VERIFICATION'), findsOneWidget);
      expect(find.text('Verification under way'), findsOneWidget);
    });

    testWidgets('provider mode, verified state', (tester) async {
      await tester.pumpWidget(
        _wrap(mode: ActiveMode.provider, status: IdentityStatus.approved),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('IDENTITY VERIFICATION'), findsOneWidget);
      expect(find.text('Verified profile'), findsOneWidget);
    });

    testWidgets('provider mode, rejected state shows action required (M7)', (
      tester,
    ) async {
      // A refused file must surface "action required" on the provider's own
      // profile, not the neutral "verify" CTA the public projection would show.
      await tester.pumpWidget(
        _wrap(mode: ActiveMode.provider, status: IdentityStatus.rejected),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('IDENTITY VERIFICATION'), findsOneWidget);
      expect(find.text('Verify my identity'), findsNothing);
      expect(find.textContaining('Action required'), findsOneWidget);
    });
  });
}
