import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'services/account_normalization.dart';

class StaffApprovalService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  /// Single source of truth for what counts as "approved" — accounts
  /// created before this feature existed have no field at all, so missing
  /// is treated the same as 'approved' so they aren't accidentally locked
  /// out. Used by both login_page.dart's login check (passing the user doc
  /// it already fetched) and checkApprovalAfterLogin() below.
  static String resolveApprovalStatus(Map<String, dynamic>? userData) {
    return normalizeAccountStatus(
      userData?['approvalStatus'] as String? ?? 'approved',
    );
  }

  Future<String> checkApprovalAfterLogin() async {
    final user = _auth.currentUser;
    if (user == null) return 'error';

    final doc = await _db.collection('users').doc(user.uid).get();

    if (!doc.exists) {
      await _auth.signOut();
      return 'error';
    }

    final status = resolveApprovalStatus(doc.data());

    if (status == 'pending' || status == 'rejected') {
      await _auth.signOut();
    }

    return status; // 'pending' | 'approved' | 'rejected'
  }

  /// Principal calls this to approve.
  Future<void> approveStaff(String uid) async {
    final principalUid = _auth.currentUser?.uid;
    await _db.collection('users').doc(uid).update({
      'approvalStatus': 'approved',
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': principalUid,
    });
  }

  Future<void> rejectStaff(String uid) async {
    final principalUid = _auth.currentUser?.uid;
    await _db.collection('users').doc(uid).update({
      'approvalStatus': 'rejected',
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': principalUid,
    });
  }

  /// Live stream of pending requests for the Principal dashboard.
  Stream<QuerySnapshot> pendingRequestsStream() {
    return _db
        .collection('users')
        .where(
          'role',
          whereIn: ['Warden', 'Gatekeeper', 'warden', 'gatekeeper'],
        )
        .where('approvalStatus', isEqualTo: 'pending')
        .orderBy('requestedAt', descending: true)
        .snapshots();
  }
}
