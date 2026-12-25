import 'package:flutter_test/flutter_test.dart';
import 'package:parent_verification_app/services/account_normalization.dart';

void main() {
  test('normalizes account email', () {
    expect(
      normalizeAccountEmail('  Parent@Example.COM  '),
      'parent@example.com',
    );
  });

  test('normalizes roles and statuses', () {
    expect(normalizeAccountRole('  PRINCIPAL '), 'principal');
    expect(normalizeAccountStatus('Pending'), 'pending');
  });
}
