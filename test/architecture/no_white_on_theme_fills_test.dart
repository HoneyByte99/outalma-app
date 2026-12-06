// Regression 2026-12-06: white text on primary, success, warning and error
// fills, which all turn light in the dark theme. Use context.oc.onFill there.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:outalma_app/src/app/app_theme.dart';

/// Whites that sit on black, a photo, the camera feed or the snackbar, never on a theme fill. Counts only shrink.
const _allowed = <String, int>{
  'lib/src/app/connectivity_banner.dart': 2,
  'lib/src/features/home/home_page.dart': 1,
  'lib/src/features/chat/chat_page.dart': 2,
  'lib/src/features/provider/service_form_page.dart': 1,
  'lib/src/features/provider/provider_dashboard_page.dart': 2,
  'lib/src/features/service/service_detail_page.dart': 2,
};

final _white = RegExp(r'\bColors\.white\b');

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('Colors.white only where the allowlist says so', () {
    final offenders = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.contains('/identity/'));
    for (final file in files) {
      final path = file.path.replaceAll(r'\', '/');
      final hits = file
          .readAsLinesSync()
          .where((l) => _white.hasMatch(l))
          .length;
      if (hits > (_allowed[path] ?? 0)) offenders.add('$path: $hits');
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'sur une couleur du theme (primary, success, warning, error), le '
          'texte passe par context.oc.onFill :\n${offenders.join('\n')}',
    );
  });

  test('onFill reads on every fill of the dark theme', () {
    const oc = OutalmaColors.dark;
    for (final fill in [oc.primary, oc.success, oc.warning, oc.error]) {
      expect(_contrast(oc.onFill, fill), greaterThanOrEqualTo(4.5));
    }
  });

  test('onFill keeps the light theme white on its navy primary', () {
    const oc = OutalmaColors.light;
    expect(oc.onFill, const Color(0xFFFFFFFF));
    expect(_contrast(oc.onFill, oc.primary), greaterThanOrEqualTo(4.5));
  });
}
