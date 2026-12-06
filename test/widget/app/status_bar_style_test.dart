// Regression 2026-12-06: a transparent AppBar over a light page (sign-in) got
// white status bar icons, because Flutter guessed a dark background. The theme
// now sets the overlay style explicitly for both brightnesses.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/app/app_theme.dart';

Future<SystemUiOverlayStyle> _styleUnder(
  WidgetTester tester,
  ThemeData theme,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(
        appBar: AppBar(backgroundColor: Colors.transparent),
      ),
    ),
  );
  final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
    find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    ),
  );
  return region.value;
}

void main() {
  testWidgets('light theme: dark status icons over a transparent app bar', (
    tester,
  ) async {
    final style = await _styleUnder(tester, AppTheme.light());
    expect(style.statusBarIconBrightness, Brightness.dark);
    expect(style.statusBarBrightness, Brightness.light);
  });

  testWidgets('dark theme: light status icons over a transparent app bar', (
    tester,
  ) async {
    final style = await _styleUnder(tester, AppTheme.dark());
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.statusBarBrightness, Brightness.dark);
  });
}
