import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Arguments of every styleFrom call in [source], parentheses balanced.
Iterable<String> _styleFromArgs(String source) sync* {
  var from = 0;
  while (true) {
    final start = source.indexOf('styleFrom(', from);
    if (start < 0) return;
    var depth = 0;
    var i = start + 'styleFrom'.length;
    for (; i < source.length; i++) {
      if (source[i] == '(') depth++;
      if (source[i] == ')' && --depth == 0) break;
    }
    yield source.substring(start, i);
    from = i;
  }
}

bool _offends(String source) =>
    _styleFromArgs(source).any((a) => a.contains('oc.success')) ||
    RegExp(r'isProvider\s*\?\s*oc\.success').hasMatch(source);

/// Success green says something is done; a button or a role never wears it
/// (design-bar.md).
void main() {
  test('the check sees a nested button style', () {
    expect(
      _offends(
        'ElevatedButton.styleFrom(minimumSize: const Size(0, 48), shape: '
        'RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), '
        'backgroundColor: oc.success)',
      ),
      isTrue,
    );
    expect(_offends('styleFrom(backgroundColor: oc.primary)'), isFalse);
  });

  test('no button style is filled with the success color', () {
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            _offends(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });
}
