import 'package:flutter_test/flutter_test.dart';
import 'package:parent_verification_app/services/request_status.dart';

void main() {
  group('RequestStatus', () {
    test('counts face and OTP matches as verified', () {
      expect(RequestStatus.isVerified('face_match'), isTrue);
      expect(RequestStatus.isVerified('otp_verified'), isTrue);
      expect(RequestStatus.isVerified('verified'), isTrue);
    });

    test('counts face failures and alerts as flagged', () {
      expect(RequestStatus.isFlagged('face_no_match'), isTrue);
      expect(RequestStatus.isFlagged('unregistered_alert'), isTrue);
      expect(RequestStatus.isFlagged('rejected'), isTrue);
      expect(RequestStatus.isFlagged('no_enrollment'), isTrue);
    });

    test('does not classify pending or unknown requests', () {
      expect(RequestStatus.isVerified('pending'), isFalse);
      expect(RequestStatus.isFlagged('pending'), isFalse);
      expect(RequestStatus.isVerified(null), isFalse);
      expect(RequestStatus.isFlagged(null), isFalse);
    });

    test('matches status regardless of letter case', () {
      expect(RequestStatus.isVerified('FACE_MATCH'), isTrue);
      expect(RequestStatus.isFlagged('Rejected'), isTrue);
    });
  });
}
