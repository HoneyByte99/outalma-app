import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:outalma_app/src/app/app_route.dart';

// Regression: under the material_ui app go_router built every screen without
// a transition, so the iOS edge swipe no longer went back anywhere.

GoRouter _router() => GoRouter(
  initialLocation: '/list',
  routes: [
    appRoute(
      path: '/list',
      builder: (context, _) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.push('/chat/1'),
            child: const Text('open'),
          ),
        ),
      ),
    ),
    appRoute(
      path: '/chat/:id',
      builder: (_, state) =>
          Scaffold(body: Text('chat ${state.pathParameters['id']}')),
    ),
  ],
);

void main() {
  testWidgets('a pushed screen goes back on an edge swipe on iOS', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(MaterialApp.router(routerConfig: _router()));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('chat 1'), findsOneWidget);

    final gesture = await tester.startGesture(const Offset(5, 300));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(400, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('chat 1'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  test('the router declares its routes through appRoute', () {
    final source = File('lib/src/app/router.dart').readAsStringSync();
    expect(RegExp(r'\bGoRoute\(').hasMatch(source), isFalse);
  });
}
