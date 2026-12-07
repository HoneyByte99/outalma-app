import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Each concept is written by one shared helper; a screen that rebuilds it
// locally is how the app came to say the same thing two ways.

Iterable<File> _dartFiles(String root) => Directory(root)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

List<String> _offenders(String root, RegExp pattern) => [
  for (final f in _dartFiles(root))
    for (final (i, line) in f.readAsLinesSync().indexed)
      if (pattern.hasMatch(line)) '${f.path}:${i + 1}',
];

void main() {
  test('dates follow the app language, never a hardcoded locale', () {
    expect(
      _offenders('lib/src', RegExp(r"DateFormat[^;]*'(fr|en)(_[A-Z]{2})?'")),
      isEmpty,
    );
  });

  test('relative times come from formatRelativeTime', () {
    expect(_offenders('lib/src', RegExp(r"'il y a |'maintenant'")), isEmpty);
  });

  test('ratings go through formatRating, decimal comma in French', () {
    expect(
      _offenders('lib/src/features', RegExp(r'toStringAsFixed\(1\)')),
      isEmpty,
    );
  });

  test('a booking pill is BookingStatusPill.of, so expiry reads the same', () {
    expect(
      _offenders(
        'lib/src/features',
        RegExp(r'BookingStatusPill\(\s*status:\s*\w+\.status'),
      ),
      isEmpty,
    );
  });

  test('a removed listing is named through titleOr, never a fallback', () {
    expect(
      _offenders(
        'lib/src/features',
        RegExp(r'serviceDetailProvider\([^)]*\)\)\s*\.valueOrNull\s*\?\.title'),
      ),
      isEmpty,
    );
    expect(
      _offenders('lib/src/features', RegExp(r'service\?\.title \?\?')),
      isEmpty,
    );
  });

  test('category names come from labelOf, in the app language', () {
    expect(
      _offenders(
        'lib/src/features',
        RegExp(r'(category|categoryId|\bc)\.label\b'),
      ),
      isEmpty,
    );
  });
}
