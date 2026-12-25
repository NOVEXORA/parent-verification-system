// lib/change_password_dialog.dart
//
// Shared "Change Password" dialog used from every staff profile
// (Principal, Warden, Gatekeeper), plus a small profile dialog for the
// Gatekeeper, which had no profile screen before.
//
// How it works: Firebase requires a recent sign-in before a password can be
// changed, so we first re-authenticate with the CURRENT password and only
// then call updatePassword(). The session stays signed in afterwards.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const _navy = Color(0xFF1D2B64);

/// Opens the change-password dialog. Call from any profile screen:
///   onPressed: () => showChangePasswordDialog(context)
Future<void> showChangePasswordDialog(BuildContext context) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _ChangePasswordDialog(),
  );
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  static const int _minLength = 8;

  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final current = _currentController.text;
    final newPassword = _newController.text;
    final confirm = _confirmController.text;

    if (current.isEmpty || newPassword.isEmpty || confirm.isEmpty) {
      setState(() => _error = 'Please fill in all three fields.');
      return;
    }
    if (newPassword.length < _minLength) {
      setState(
        () => _error = 'New password must be at least $_minLength characters.',
      );
      return;
    }
    if (newPassword == current) {
      setState(
        () => _error = 'New password must be different from the current one.',
      );
      return;
    }
    if (newPassword != confirm) {
      setState(() => _error = 'New password and confirmation do not match.');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      setState(() => _error = 'You are not signed in. Please log in again.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      // 1. Prove the person at the keyboard knows the current password.
      final credential = EmailAuthProvider.credential(
        email: email,
        password: current,
      );
      await user.reauthenticateWithCredential(credential);

      // 2. Now it is safe to set the new one.
      await user.updatePassword(newPassword);

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Password changed successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String message;
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Current password is incorrect.';
          break;
        case 'weak-password':
          message = 'New password is too weak. Try a longer one.';
          break;
        case 'requires-recent-login':
          message =
              'For security, please log out, log in again, then retry.';
          break;
        case 'too-many-requests':
          message = 'Too many attempts. Please wait a while and try again.';
          break;
        case 'network-request-failed':
          message = 'Network error. Check your connection and try again.';
          break;
        default:
          message = e.message ?? 'Could not change the password.';
      }
      setState(() {
        _isSaving = false;
        _error = message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = 'Something went wrong: $e';
      });
    }
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool hidden,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: controller,
      obscureText: hidden,
      enabled: !_isSaving,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          icon: Icon(hidden ? Icons.visibility_off : Icons.visibility),
          onPressed: onToggle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Change Password',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _passwordField(
              controller: _currentController,
              label: 'Current Password',
              hidden: _hideCurrent,
              onToggle: () => setState(() => _hideCurrent = !_hideCurrent),
            ),
            const SizedBox(height: 14),
            _passwordField(
              controller: _newController,
              label: 'New Password',
              hidden: _hideNew,
              onToggle: () => setState(() => _hideNew = !_hideNew),
            ),
            const SizedBox(height: 14),
            _passwordField(
              controller: _confirmController,
              label: 'Confirm New Password',
              hidden: _hideConfirm,
              onToggle: () => setState(() => _hideConfirm = !_hideConfirm),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'At least $_minLength characters.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            minimumSize: const Size(130, 44),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Update'),
        ),
      ],
    );
  }
}

/// Profile dialog for the Gatekeeper (who had no profile screen before).
/// Shows name / email / phone / role and a Change Password button.
class StaffProfileDialog extends StatelessWidget {
  const StaffProfileDialog({super.key});

  Future<Map<String, dynamic>?> _load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    return doc.data();
  }

  Widget _row(String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6FB),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF172B4D),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            content: const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final data = snapshot.data;
        final name = data?['name']?.toString() ?? '--';
        final email = data?['email']?.toString() ??
            FirebaseAuth.instance.currentUser?.email ??
            '--';
        final phone = data?['phone']?.toString() ?? '--';
        final role = data?['role']?.toString() ?? 'Gatekeeper';

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _navy,
                child: Icon(Icons.person, color: Colors.white),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'My Profile',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _row('Name', name),
              const SizedBox(height: 10),
              _row('Email', email),
              const SizedBox(height: 10),
              _row('Phone', phone),
              const SizedBox(height: 10),
              _row('Role', role),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => showChangePasswordDialog(context),
              icon: const Icon(Icons.lock_reset),
              label: const Text('Change Password'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}