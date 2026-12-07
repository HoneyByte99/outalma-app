import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_shell.dart';
import 'package:uikit_tab_bar/uikit_tab_bar.dart';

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
        l10n.navHome,
        l10n.navMissions,
        l10n.navChats,
        l10n.navProfile,
      ]);
      expect(tabs.map((t) => t.badge), [null, '2', null, null]);
    });

    test('both modes show the same home tab', () {
      final client = nativeClientTabs(l10n, 0).first;
      final provider = nativeProviderTabs(l10n, 0).first;
      expect(provider.label, client.label);
      expect(provider.icon, client.icon);
      expect(provider.selectedIcon, client.selectedIcon);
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

  group('NestedScrollForwarder', () {
    Future<List<int>> depthsSeen(WidgetTester tester, Widget content) async {
      final controller = _RecordingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: NestedScrollForwarder(controller: controller, child: content),
        ),
      );
      await tester.drag(find.text('item 3'), const Offset(0, -200));
      await tester.pump();
      return controller.depths;
    }

    testWidgets('hands a list inside a TabBarView to the bar as primary', (
      tester,
    ) async {
      final depths = await depthsSeen(
        tester,
        DefaultTabController(length: 1, child: TabBarView(children: [_list()])),
      );
      expect(depths, isNotEmpty);
      expect(depths.toSet(), {0});
    });

    testWidgets('leaves a top-level list to the package', (tester) async {
      expect(await depthsSeen(tester, _list()), isEmpty);
    });

    testWidgets('reports the user scrolling down, then back up', (
      tester,
    ) async {
      final controller = _RecordingController();
      addTearDown(controller.dispose);
      final directions = <ScrollDirection>[];
      await tester.pumpWidget(
        MaterialApp(
          home: NestedScrollForwarder(
            controller: controller,
            onUserScroll: directions.add,
            child: DefaultTabController(
              length: 1,
              child: TabBarView(children: [_list()]),
            ),
          ),
        ),
      );
      await tester.drag(find.text('item 3'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(directions.last, ScrollDirection.reverse);

      await tester.drag(find.text('item 8'), const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(directions.last, ScrollDirection.forward);
    });
  });

  group('native tab labels', () {
    test('the remeasure mark changes every label, invisibly', () {
      final plain = nativeClientTabs(l10n, 0);
      final marked = nativeClientTabs(l10n, 0, nativeLabelRemeasure);
      for (var i = 0; i < plain.length; i++) {
        expect(marked[i].label, isNot(plain[i].label));
        expect(
          marked[i].label.replaceAll(nativeLabelRemeasure, ''),
          plain[i].label,
        );
      }
      expect(
        nativeProviderTabs(l10n, 0, nativeLabelRemeasure).map((t) => t.label),
        everyElement(endsWith(nativeLabelRemeasure)),
      );
    });
  });
}

Widget _list() => ListView(
  children: [
    for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('item $i')),
  ],
);

class _RecordingController extends UIKitTabBarController {
  final depths = <int>[];

  @override
  bool handleScrollNotification(ScrollNotification notification) {
    depths.add(notification.depth);
    return false;
  }
}
