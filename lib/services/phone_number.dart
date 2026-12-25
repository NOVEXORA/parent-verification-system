/// Phone number helpers for the Parent Portal (India default).
///
/// Firebase Phone Auth returns E.164 numbers. Existing student records may
/// still contain a ten digit Indian number, so callers can query both formats.
String normalizePhoneNumber(String input, {String defaultCountryCode = '91'}) {
  final compact = input.trim().replaceAll(RegExp(r'[\s().-]'), '');
  if (compact.startsWith('+')) {
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(compact)) {
      throw const FormatException('Enter a valid phone number with country code.');
    }
    return compact;
  }

  final digits = compact.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10 && defaultCountryCode == '91') {
    return '+$defaultCountryCode$digits';
  }
  if (defaultCountryCode == '91' && digits.length == 12 && digits.startsWith('91')) {
    return '+$digits';
  }
  throw const FormatException('Enter a valid phone number with country code.');
}

String legacyPhoneDigits(String e164Phone) {
  if (e164Phone.startsWith('+91') && e164Phone.length == 13) {
    return e164Phone.substring(3);
  }
  return e164Phone;
}
