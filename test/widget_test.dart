// Smoke test — verifies that the app widget tree boots without crashing.
// OutalmaServiceApp requires ProviderScope since it is a ConsumerWidget.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:outalma_app/src/app/app.dart';

void main() {
  testWidgets('Smoke test — app boots with ProviderScope', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: OutalmaServiceApp()));

    // The app should render a router-backed MaterialApp variant.
    expect(find.byType(Router<Object>), findsOneWidget);
  });
}
