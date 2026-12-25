import 'account_normalization.dart';

class RequestStatus {
  const RequestStatus._();

  static bool isVerified(String? status) {
    final normalizedStatus = status == null
        ? null
        : normalizeAccountStatus(status);
    return normalizedStatus == 'verified' ||
        normalizedStatus == 'face_match' ||
        normalizedStatus == 'face_verified' ||
        normalizedStatus == 'otp_verified';
  }

  static bool isFlagged(String? status) {
    final normalizedStatus = status == null
        ? null
        : normalizeAccountStatus(status);
    return normalizedStatus == 'rejected' ||
        normalizedStatus == 'no_enrollment' ||
        normalizedStatus == 'face_no_match' ||
        normalizedStatus == 'no_registered_faces' ||
        normalizedStatus == 'unregistered_alert';
  }
}
