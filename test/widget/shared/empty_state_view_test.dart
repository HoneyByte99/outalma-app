import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/features/shared/empty_state_view.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('the error state reads the same everywhere and retries', (
    tester,
  ) async {
    var retried = 0;
    await tester.pumpWidget(
      _wrap(EmptyStateView.error(onRetry: () => retried++)),
    );
    expect(find.text('Loading error'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });

  testWidgets('an empty state shows its title, message and action', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      _wrap(
        EmptyStateView(
          icon: Icons.inbox_outlined,
          title: 'Nothing yet',
          message: 'Requests appear here.',
          actionLabel: 'Browse',
          actionIcon: Icons.search_rounded,
          onAction: () => tapped = true,
        ),
      ),
    );
    expect(find.text('Nothing yet'), findsOneWidget);
    expect(find.text('Requests appear here.'), findsOneWidget);
    await tester.tap(find.text('Browse'));
    expect(tapped, isTrue);
  });
}
