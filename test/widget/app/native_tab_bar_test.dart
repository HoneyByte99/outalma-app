import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_shell.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));

  group('native tab bar tabs', () {
    test('client mode keeps the four logical tabs in order', () {
      final tabs = nativeClientTabs(l10n, 0);
      expect(tabs.map((t) => t.id), ['0', '1', '2', '3']);
      expect(tabs.map((t) => t.label), [
        l10n.navHome,
        l10n.navBookings,
        l10n.navChats,
        l10n.navProfile,
      ]);
      expect(tabs.every((t) => t.badge == null), isTrue);
    });

    test('active bookings badge the bookings tab only', () {
      final tabs = nativeClientTabs(l10n, 3);
      expect(tabs.map((t) => t.badge), [null, '3', null, null]);
    });

    test('provider mode badges the missions tab with the inbox size', () {
      final tabs = nativeProviderTabs(l10n, 2);
      expect(tabs.map((t) => t.label), [
        l10n.navDashboard,
        l10n.navMissions,
        l10n.navChats,
        l10n.navProfile,
      ]);
      expect(tabs.map((t) => t.badge), [null, '2', null, null]);
    });
  });

  group('BarInsetYieldsToKeyboard', () {
    Future<EdgeInsets> paddingSeen(WidgetTester tester, double keyboard) async {
      late EdgeInsets seen;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            padding: const EdgeInsets.only(top: 47, bottom: 83),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: BarInsetYieldsToKeyboard(
            child: Builder(
              builder: (context) {
                seen = MediaQuery.paddingOf(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      return seen;
    }

    testWidgets('keeps the bar inset while the keyboard is down', (
      tester,
    ) async {
      expect(
        await paddingSeen(tester, 0),
        const EdgeInsets.only(top: 47, bottom: 83),
      );
    });

    testWidgets('drops only the bottom inset under the keyboard', (
      tester,
    ) async {
      expect(await paddingSeen(tester, 336), const EdgeInsets.only(top: 47));
    });
  });
}
