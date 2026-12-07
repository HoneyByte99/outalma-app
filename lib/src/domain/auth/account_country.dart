// The market an account belongs to, one of the two the server accepts.

const _africanRegions = {
  'SN', 'MA', 'DZ', 'TN', 'CI', 'ML', 'GN', 'BF', 'NE', 'TG', 'BJ', 'CM', //
};

/// Senegal for an African number (every dial code in Africa starts with +2),
/// France for any other.
String accountCountryForPhone(String phoneE164) =>
    phoneE164.startsWith('+2') ? 'SN' : 'FR';

/// The same rule for an email sign-up, read from the device region.
String accountCountryForRegion(String? region) =>
    _africanRegions.contains(region?.toUpperCase()) ? 'SN' : 'FR';
