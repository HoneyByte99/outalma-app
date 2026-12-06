import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every confirmation, prompt or notice goes through showConfirmSheet or
/// showTextSheet (design-bar.md): no Material dialog comes back.
void main() {
  test('no dialog is shown anywhere under lib', () {
    final raw = RegExp(r'\b(showDialog|AlertDialog|showCupertinoDialog)\b');
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            raw.hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });
}
