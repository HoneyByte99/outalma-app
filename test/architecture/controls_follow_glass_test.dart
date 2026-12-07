import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The OTP lab is a developer screen, outside the product.
const _allowed = {
  'lib/src/features/shared/app_switch.dart',
  'lib/src/features/auth/otp_lab/otp_lab_page.dart',
};

final _forbidden = RegExp(
  r'(?<![A-Za-z_])(TabBar\(|SegmentedButton|Switch\(|Switch\.adaptive|SwitchListTile|CupertinoSwitch|CupertinoSegmentedControl|CupertinoSlidingSegmentedControl)',
);

bool _offends(String source) => _forbidden.hasMatch(source);

/// Choices and toggles follow the native glass tab bar (design-bar.md).
void main() {
  test('the check tells a stock control from ours', () {
    expect(_offends('bottom: TabBar(tabs: tabs)'), isTrue);
    expect(_offends('Switch.adaptive(value: v)'), isTrue);
    expect(_offends('SegmentedButton<int>(segments: s)'), isTrue);
    expect(_offends('bottom: CapsuleTabBar(controller: c)'), isFalse);
    expect(_offends('AppSwitch(value: v)'), isFalse);
    expect(_offends('CalendarFormatSwitch(format: f)'), isFalse);
  });

  test('no screen uses a stock tab bar, segmented button or switch', () {
    final offenders = [
      for (final file in Directory('lib/src').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !_allowed.contains(file.path) &&
            _offends(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });
}
