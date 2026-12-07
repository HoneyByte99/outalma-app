import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/auth/account_country.dart';

void main() {
  test('an African number belongs to the Senegal market', () {
    expect(accountCountryForPhone('+221770000001'), 'SN');
    expect(accountCountryForPhone('+225070000001'), 'SN');
  });

  test('any other number belongs to the France market', () {
    expect(accountCountryForPhone('+33612345678'), 'FR');
    expect(accountCountryForPhone('+32470000001'), 'FR');
    expect(accountCountryForPhone('+15145550000'), 'FR');
  });

  test('the device region follows the same rule', () {
    expect(accountCountryForRegion('SN'), 'SN');
    expect(accountCountryForRegion('ci'), 'SN');
    expect(accountCountryForRegion('FR'), 'FR');
    expect(accountCountryForRegion(null), 'FR');
  });
}
