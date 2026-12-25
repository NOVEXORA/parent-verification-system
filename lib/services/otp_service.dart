import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'phone_number.dart';

/// Handles OTP generation and verification for the Parent Verification System.
///
/// OTP codes are written to Firestore and read live by the Parent Portal
/// (see parent_home_page.dart), which is protected by Firestore rules that
/// allow only staff and the matching verified parent email to read them.
class OtpService {
  static final _firestore = FirebaseFirestore.instance;
  static const otpValidityMinutes = 5;
  static const maxOtpAttempts = 5;

  static String _generateCode() {
    final rnd = Random.secure();
    return List.generate(6, (_) => rnd.nextInt(10)).join();
  }

  /// Creates a pending OTP request for the selected registered relative.
  static Future<DocumentReference<Map<String, dynamic>>> sendOtpRequest({
    required String studentId,
    required String studentName,
    required String parentPhone,
    required String parentEmail,
    String? visitorName,
    String? relationship,
  }) async {
    final code = _generateCode();
    final now = DateTime.now();
    final phoneInput = parentPhone.trim();
    final phoneE164 = phoneInput.isEmpty
        ? ''
        : normalizePhoneNumber(phoneInput);
    final email = parentEmail.trim().toLowerCase();

    return _firestore.collection('otpRequests').add({
      'studentId': studentId,
      'studentName': studentName,
      'parentPhone': phoneE164,
      'parentEmail': email,
      'parentEmailNormalized': email,
      'visitorName': visitorName ?? 'Unknown Visitor',
      'relationship': relationship,
      'code': code,
      // pending | verified | expired | cancelled | locked
      'status': 'pending',
      'failedAttempts': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        now.add(const Duration(minutes: otpValidityMinutes)),
      ),
    });
  }

  /// The Gatekeeper calls this with the code the parent read out.
  static Future<bool> verifyOtp({
    required String otpRequestId,
    required String enteredCode,
  }) async {
    final ref = _firestore.collection('otpRequests').doc(otpRequestId);
    return _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(ref);
      if (!snap.exists) return false;

      final data = snap.data()!;
      if (data['status'] != 'pending') return false;
      final expiresAt = (data['expiresAt'] as Timestamp?)?.toDate();
      if (expiresAt == null || DateTime.now().isAfter(expiresAt)) {
        transaction.update(ref, {'status': 'expired'});
        return false;
      }

      final attempts = (data['failedAttempts'] as num?)?.toInt() ?? 0;
      if (attempts >= maxOtpAttempts) return false;
      if ((data['code']?.toString() ?? '') != enteredCode.trim()) {
        final nextAttempts = attempts + 1;
        transaction.update(ref, {
          'failedAttempts': nextAttempts,
          if (nextAttempts >= maxOtpAttempts) 'status': 'locked',
        });
        return false;
      }

      transaction.update(ref, {
        'status': 'verified',
        'verifiedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  static Future<void> cancelOtp(String otpRequestId) {
    return _firestore.collection('otpRequests').doc(otpRequestId).update({
      'status': 'cancelled',
    });
  }
}
