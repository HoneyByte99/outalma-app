import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/features/shared/large_title_app_bar.dart';
import 'package:outalma_app/src/features/shared/scroll_fold.dart';

Widget _list(String tab) => ListView(
  children: [
    for (var i = 0; i < 40; i++)
      SizedBox(height: 60, child: Text('$tab item $i')),
  ],
);

// The layout of the Réservations, Chats and Missions tabs.
Widget _tabPage() => MaterialApp(
  theme: AppTheme.light(),
  home: DefaultTabController(
    length: 2,
    child: Scaffold(
      body: ScrollFold(
        builder: (context, fold) => NestedScrollView(
          controller: fold.outer,
          headerSliverBuilder: (context, _) => [
            LargeTitleSliverAppBar(
              title: 'Title',
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Now'),
                  Tab(text: 'Past'),
                ],
              ),
              bottomReveal: fold.reveal,
            ),
          ],
          body: TabBarView(children: [_list('now'), _list('past')]),
        ),
      ),
    ),
  ),
);

Future<void> _drag(WidgetTester tester, double dy) async {
  await tester.drag(
    find.textContaining('now item').hitTestable().first,
    Offset(0, dy),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('the tabs fold on scroll down and come back on scroll up', (
    tester,
  ) async {
    await tester.pumpWidget(_tabPage());
    expect(find.text('Past').hitTestable(), findsOneWidget);

    await _drag(tester, -600);
    expect(find.text('Past').hitTestable(), findsNothing);
    expect(find.text('Title'), findsWidgets, reason: 'the title bar stays');

    await _drag(tester, 80);
    expect(find.text('Past').hitTestable(), findsOneWidget);
  });

  testWidgets('folding the large header alone leaves the tabs', (tester) async {
    await tester.pumpWidget(_tabPage());
    // Short of the large title's height: only the outer header moves.
    await _drag(tester, -40);
    expect(find.text('Past').hitTestable(), findsOneWidget);
  });

  test('a folded part reports its shown height', () {
    const bar = TabBar(tabs: [Tab(text: 'A')]);
    expect(
      const FoldedPreferredSize(reveal: 0.5, child: bar).preferredSize.height,
      bar.preferredSize.height / 2,
    );
  });
}
