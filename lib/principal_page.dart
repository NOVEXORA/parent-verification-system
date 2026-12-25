import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'homepage.dart';
import 'staff_approval_service.dart';
import 'student_records_page.dart';
import 'change_password_dialog.dart';
import 'services/request_status.dart';
import 'services/account_normalization.dart';
import 'widgets/gate_activity_export_button.dart';

const _blue = Color(0xFF1D2B64);

class PrincipalDashboard extends StatelessWidget {
  const PrincipalDashboard({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F6FB),
    drawer: Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: _blue),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  'Quick Actions',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('Student Records'),
              subtitle: const Text('Browse students'),
              onTap: () => _openDrawerPage(context, const StudentRecordsPage()),
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts_outlined),
              title: const Text('Warden Management'),
              subtitle: const Text('View, add, or remove wardens'),
              onTap: () => _openDrawerPage(
                context,
                const StaffManagementPage(role: 'Warden'),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Principal Management'),
              subtitle: const Text('View or remove Principal accounts'),
              onTap: () => _openDrawerPage(
                context,
                const StaffManagementPage(role: 'Principal'),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Gatekeeper Management'),
              subtitle: const Text('View, add, or remove gatekeepers'),
              onTap: () => _openDrawerPage(
                context,
                const StaffManagementPage(role: 'Gatekeeper'),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.how_to_reg_outlined),
              title: const Text('Pending Approvals'),
              subtitle: const Text('Review staff requests'),
              onTap: () =>
                  _openDrawerPage(context, const PendingApprovalsPage()),
            ),
            ListTile(
              leading: const Icon(Icons.insights_outlined),
              title: const Text('Today Activity'),
              subtitle: const Text('Review gate activity'),
              onTap: () => _openDrawerPage(context, const ActivityPage()),
            ),
          ],
        ),
      ),
    ),
    appBar: AppBar(
      title: Text('Principal Dashboard'),
      centerTitle: true,
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          icon: const Icon(Icons.account_circle_outlined),
          tooltip: 'My Profile',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PrincipalProfilePage()),
          ),
        ),
        const GateActivityExportButton(compact: true),
        IconButton(
          icon: const Icon(Icons.logout),
          tooltip: 'Logout',
          onPressed: () async {
            final user = FirebaseAuth.instance.currentUser;
            if (user != null) {
              final now = DateTime.now();
              await FirebaseFirestore.instance.collection('logoutHistory').add({
                'email': user.email,
                'role': 'Principal',
                'date': DateFormat('dd-MM-yyyy').format(now),
                'time': DateFormat('hh:mm a').format(now),
                'timestamp': FieldValue.serverTimestamp(),
              });
            }
            await FirebaseAuth.instance.signOut();
            if (context.mounted) {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const HomePage()),
                (_) => false,
              );
            }
          },
        ),
      ],
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Overview',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1D2B64),
                ),
              ),
              const SizedBox(height: 16),
              // Fixed-height cards: no more overflow on any screen width.
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  mainAxisExtent: 104, // was 88
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                children: [
                  _count(
                    'Students',
                    FirebaseFirestore.instance
                        .collection('students')
                        .snapshots(),
                    Icons.school_outlined,
                    _blue,
                  ),
                  _pendingApprovalsCount(),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'Today At Gate',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1D2B64),
                ),
              ),
              const SizedBox(height: 12),
              const _TodaySummary(),
            ],
          ),
        ),
      ),
    ),
  );

  void _openDrawerPage(BuildContext context, Widget page) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Widget _count(
    String title,
    Stream<QuerySnapshot> stream,
    IconData icon,
    Color color,
  ) => StreamBuilder<QuerySnapshot>(
    stream: stream,
    builder: (_, s) => _card(title, s.data?.docs.length ?? 0, icon, color),
  );

  Widget _pendingApprovalsCount() => StreamBuilder<
    DocumentSnapshot<Map<String, dynamic>>
  >(
    stream: FirebaseFirestore.instance
        .collection('users')
        .doc(FirebaseAuth.instance.currentUser?.uid)
        .snapshots(),
    builder: (_, principal) {
      final collegeCode = principal.data?.data()?['collegeCode']?.toString();
      if ((collegeCode ?? '').isEmpty) {
        return _card('Pending Staff Approvals', 0,
            Icons.how_to_reg_outlined, const Color(0xFFFF9800));
      }
      return _count(
        'Pending Staff Approvals',
        FirebaseFirestore.instance
            .collection('users')
            .where('role', whereIn: ['Warden', 'Gatekeeper', 'warden', 'gatekeeper'])
            .where('collegeCode', isEqualTo: collegeCode)
            .where('approvalStatus', isEqualTo: 'pending')
            .snapshots(),
        Icons.how_to_reg_outlined,
        const Color(0xFFFF9800),
      );
    },
  );

  Widget _card(String title, int count, IconData icon, Color color) => _panel(
    Row(
      children: [
        CircleAvatar(
          radius: 25,
          backgroundColor: color.withValues(alpha: .12),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                title,
                style: const TextStyle(fontSize: 13),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _panel(Widget child) => Container(
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: const Color(0xFFD9E3F0)),
  ),
  child: child,
);

class _TodaySummary extends StatelessWidget {
  const _TodaySummary();
  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final start = DateTime(n.year, n.month, n.day);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('requests')
          .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where(
            'createdAt',
            isLessThan: Timestamp.fromDate(start.add(const Duration(days: 1))),
          )
          .snapshots(),
      builder: (_, s) {
        final items = s.data?.docs.map((d) => d.data()).toList() ?? [];
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _summary('Arrivals', items.length, Icons.groups_2_outlined, _blue),
            _summary(
              'Verified',
              items
                  .where(
                    (x) => RequestStatus.isVerified(x['status']?.toString()),
                  )
                  .length,
              Icons.verified_outlined,
              Colors.green,
            ),
            _summary(
              'Flagged',
              items
                  .where(
                    (x) => RequestStatus.isFlagged(x['status']?.toString()),
                  )
                  .length,
              Icons.cancel_outlined,
              Colors.red,
            ),
          ],
        );
      },
    );
  }

  Widget _summary(String title, int value, IconData icon, Color color) =>
      SizedBox(
        width: 245,
        child: _panel(
          Row(
            children: [
              Icon(icon, size: 34, color: color),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$value',
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(title),
                ],
              ),
            ],
          ),
        ),
      );
}

class PrincipalProfilePage extends StatelessWidget {
  const PrincipalProfilePage({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: Text('My Profile'),
        backgroundColor: _blue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots(),
        builder: (context, s) {
          final d = s.data?.data() ?? {};
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _blue,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 40,
                      child: Icon(Icons.person, size: 45),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      d['name']?.toString() ?? 'Role Principal',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Principal Administrator',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _panel(
                Column(
                  children: [
                    _line(
                      Icons.person_outline,
                      'Name',
                      d['name']?.toString() ?? '--',
                    ),
                    _line(
                      Icons.email_outlined,
                      'Email',
                      d['email']?.toString() ?? user.email ?? '--',
                    ),
                    _line(
                      Icons.phone_outlined,
                      'Phone',
                      d['phone']?.toString() ?? '--',
                    ),
                    _line(
                      Icons.admin_panel_settings_outlined,
                      'Role',
                      d['role']?.toString() ?? 'Role Principal',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () => _edit(context, d),
                icon: const Icon(Icons.edit_outlined),
                label: Text('Edit Profile'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => showChangePasswordDialog(context),
                icon: const Icon(Icons.lock_reset),
                label: const Text('Change Password'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _line(IconData icon, String label, String value) => ListTile(
    leading: Icon(icon, color: _blue),
    title: Text(label),
    subtitle: Text(value),
  );
  Future<void> _edit(BuildContext context, Map<String, dynamic> data) async {
    final u = FirebaseAuth.instance.currentUser!;
    final name = TextEditingController(text: data['name']?.toString() ?? '');
    final email = TextEditingController(
      text: data['email']?.toString() ?? u.email ?? '',
    );
    final phone = TextEditingController(text: data['phone']?.toString() ?? '');
    await showDialog(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: email,
              decoration: InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              textCapitalization: TextCapitalization.none,
              autocorrect: false,
            ),
            TextField(
              controller: phone,
              decoration: InputDecoration(labelText: 'Phone Number'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final normalizedEmail = normalizeAccountEmail(email.text);
              if (normalizedEmail != normalizeAccountEmail(u.email ?? '')) {
                await u.verifyBeforeUpdateEmail(normalizedEmail);
              }
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(u.uid)
                  .set({
                    'name': name.text.trim(),
                    'email': normalizedEmail,
                    'phone': phone.text.trim(),
                  }, SetOptions(merge: true));
              if (dialog.mounted) Navigator.pop(dialog);
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
  }
}

class StaffManagementPage extends StatelessWidget {
  final String role;
  const StaffManagementPage({super.key, required this.role});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F6FB),
    appBar: AppBar(
      title: Text('$role Management'),
      backgroundColor: _blue,
      foregroundColor: Colors.white,
    ),
    floatingActionButton: role.toLowerCase() == 'principal'
        ? null
        : FloatingActionButton.extended(
            onPressed: () => _add(context),
            icon: const Icon(Icons.person_add),
            label: Text('Add $role'),
          ),
    body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .snapshots(),
      builder: (context, s) {
        if (s.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final collegeCode = s.data?.data()?['collegeCode']?.toString();
        if (collegeCode == null || collegeCode.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Your Principal account has no college assigned.'),
            ),
          );
        }
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .where('role', whereIn: [role, role.toLowerCase()])
              .where('collegeCode', isEqualTo: collegeCode)
              .snapshots(),
          builder: (context, s) {
        final users = s.data?.docs ?? [];
        if (s.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (users.isEmpty) {
          return Center(child: Text('No ${role.toLowerCase()} found'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: users.length,
          itemBuilder: (_, i) {
            final doc = users[i];
            final d = doc.data();
            final approvalStatus = d['approvalStatus']?.toString();
            return Card(
              child: ListTile(
                leading: Icon(
                  role == 'Warden'
                      ? Icons.badge
                      : role == 'Principal'
                      ? Icons.admin_panel_settings
                      : Icons.security,
                ),
                title: Text(d['name']?.toString() ?? role),
                subtitle: Text('${d['email'] ?? '--'}\n${d['phone'] ?? '--'}'),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (approvalStatus == 'pending')
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: .15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Pending',
                          style: const TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      tooltip: 'Delete account',
                      onPressed: () => _deleteStaffAccount(context, doc),
                    ),
                  ],
                ),
              ),
            );
          },
        );
          },
        );
      },
    ),
  );
  String _generateTempPassword() {
    const chars =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#%';
    final random = Random.secure();
    return List.generate(12, (_) => chars[random.nextInt(chars.length)]).join();
  }

  bool _isValidEmail(String email) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);

   Future<void> _deleteStaffAccount(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> staff,
  ) async {
    if (staff.id == FirebaseAuth.instance.currentUser?.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot delete your own account.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete $role account?'),
        content: Text(
          'This deletes the profile of ${staff.data()['email'] ?? 'this account'}, '
          'so they can no longer log in. They can register again with the same '
          'email and wait for approval.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(staff.id)
          .delete();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Staff profile deleted successfully.')),
      );
    } on FirebaseException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message ?? 'Could not delete the profile.'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not delete the profile: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _add(BuildContext context) async {
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    bool isSaving = false;
    String? errorText;
    final principalDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(FirebaseAuth.instance.currentUser?.uid)
        .get();
    final principalData = principalDoc.data() ?? {};
    final principalCollegeCode = principalData['collegeCode']?.toString();
    final principalCollegeName = principalData['collegeName']?.toString();
    if ((principalCollegeCode ?? '').isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Assign a college to your Principal account first.')),
        );
      }
      return;
    }

    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialogState) => AlertDialog(
          title: Text('Add $role'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(labelText: 'Full Name'),
              ),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                textCapitalization: TextCapitalization.none,
                autocorrect: false,
                decoration: InputDecoration(labelText: 'Email'),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: 'Phone'),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 8),
                Text(errorText!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dialog),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final trimmedName = name.text.trim();
                      final trimmedEmail = normalizeAccountEmail(email.text);
                      final trimmedPhone = phone.text.trim();

                      if (trimmedName.isEmpty || trimmedEmail.isEmpty) {
                        setDialogState(() => errorText = 'Name Email Required');
                        return;
                      }
                      if (!_isValidEmail(trimmedEmail)) {
                        setDialogState(() => errorText = 'Enter Valid Email');
                        return;
                      }

                      setDialogState(() {
                        isSaving = true;
                        errorText = null;
                      });

                      FirebaseApp? secondaryApp;
                      try {
                        // Duplicate-email guard.
                        final existing = await FirebaseFirestore.instance
                            .collection('users')
                            .where('email', isEqualTo: trimmedEmail)
                            .limit(1)
                            .get();
                        if (existing.docs.isNotEmpty) {
                          setDialogState(() {
                            isSaving = false;
                            errorText = 'Account Already Exists';
                          });
                          return;
                        }

                        secondaryApp = await Firebase.initializeApp(
                          name:
                              'staffCreation_${DateTime.now().millisecondsSinceEpoch}',
                          options: Firebase.app().options,
                        );
                        final secondaryAuth = FirebaseAuth.instanceFor(
                          app: secondaryApp,
                        );

                        final tempPassword = _generateTempPassword();
                        final credential = await secondaryAuth
                            .createUserWithEmailAndPassword(
                              email: trimmedEmail,
                              password: tempPassword,
                            );
                        final newUser = credential.user!;
                        await newUser.sendEmailVerification();

                        // Doc ID MUST be the auth UID — login_page.dart's role
                        // check reads users/{signedInUser.uid}, so anything
                        // else would silently fail at login.
                        // No 'approvalStatus' set here on purpose: staff the
                        // Principal creates herself are implicitly approved
                        // (login_page.dart treats a missing field as approved).
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(newUser.uid)
                            .set({
                              'name': trimmedName,
                              'email': trimmedEmail,
                              'phone': trimmedPhone,
                              'role': role,
                              'collegeCode': principalCollegeCode,
                              'collegeName': principalCollegeName,
                              'createdAt': FieldValue.serverTimestamp(),
                            });

                        await secondaryAuth.signOut();
                        await secondaryApp.delete();

                        if (dialog.mounted) Navigator.pop(dialog);
                        if (context.mounted) {
                          showDialog(
                            context: context,
                            builder: (confirm) => AlertDialog(
                              title: Text('Account Created Title'),
                              content: SelectableText(
                                '$role account created for $trimmedEmail. Temporary password: $tempPassword',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(confirm),
                                  child: Text('Done'),
                                ),
                              ],
                            ),
                          );
                        }
                      } on FirebaseAuthException catch (e) {
                        final msg = e.code == 'email-already-in-use'
                            ? 'Account Already Exists'
                            : e.message ?? 'Could Not Create Account';
                        setDialogState(() {
                          isSaving = false;
                          errorText = msg;
                        });
                        if (secondaryApp != null) {
                          await secondaryApp.delete();
                        }
                      } catch (e) {
                        setDialogState(() {
                          isSaving = false;
                          errorText = 'Something went wrong: $e';
                        });
                        if (secondaryApp != null) {
                          await secondaryApp.delete();
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Principal-only screen: Wardens/Gatekeepers who self-registered and are
/// waiting for approval before they can log in (see login_page.dart's
/// approvalStatus check and registration_page.dart's 'pending' write).
class PendingApprovalsPage extends StatelessWidget {
  const PendingApprovalsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F6FB),
    appBar: AppBar(
      title: Text('Pending Approvals'),
      backgroundColor: const Color.fromARGB(255, 3, 14, 56),
      foregroundColor: Colors.white,
    ),
    body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser?.uid)
          .snapshots(),
      builder: (context, s) {
        final collegeCode = s.data?.data()?['collegeCode']?.toString();
        if (s.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if ((collegeCode ?? '').isEmpty) {
          return const Center(child: Text('Your Principal account has no college assigned.'));
        }
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .where('role', whereIn: ['Warden', 'Gatekeeper', 'warden', 'gatekeeper'])
              .where('collegeCode', isEqualTo: collegeCode)
              .where('approvalStatus', isEqualTo: 'pending')
              .orderBy('requestedAt', descending: true)
              .snapshots(),
          builder: (context, s) {
        if (s.hasError) {
          // Likely a missing composite index on first run — check the
          // console link in the debug log if this shows up.
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Something went wrong:\n${s.error}'),
            ),
          );
        }
        if (s.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = s.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(child: Text('No Pending Approvals'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final doc = docs[i];
            final d = doc.data();
            final role = d['role']?.toString() ?? '--';

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: _blue,
                  child: Icon(
                    normalizeAccountRole(role) == 'warden'
                        ? Icons.badge
                        : Icons.security,
                    color: Colors.white,
                  ),
                ),
                title: Text(d['name']?.toString() ?? '--'),
                subtitle: Text(
                  '$role\n${d['email'] ?? '--'} • ${d['phone'] ?? '--'}',
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      tooltip: 'Approve',
                      onPressed: () => _decide(context, doc.id, 'approved'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.cancel, color: Colors.red),
                      tooltip: 'Reject',
                      onPressed: () => _decide(context, doc.id, 'rejected'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
          },
        );
      },
    ),
  );

  Future<void> _decide(
    BuildContext context,
    String uid,
    String decision,
  ) async {
    try {
      final service = StaffApprovalService();
      if (decision == 'approved') {
        await service.approveStaff(uid);
      } else {
        await service.rejectStaff(uid);
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(decision == 'approved' ? 'Staff Approved' : 'Staff Rejected'),
          backgroundColor: decision == 'approved' ? Colors.green : Colors.red,
        ),
      );
    } on FirebaseException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.message ?? 'Could not update staff approval.'),
        backgroundColor: Colors.red,
      ));
    }
  }
}
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  String _activityTitle(Map<String, dynamic> data, String status) {
    final savedTitle = (data['visitorName'] ?? data['name'] ?? data['title'])
        ?.toString()
        .trim();
    final normalizedTitle = savedTitle?.replaceAll('’', "'").toLowerCase();
    final isPlaceholder = savedTitle == null ||
        savedTitle.isEmpty ||
        normalizedTitle == 'todays activity title' ||
        normalizedTitle == "today's activity title" ||
        normalizedTitle == 'visitor';
    if (savedTitle != null && !isPlaceholder) return savedTitle;

    if (RequestStatus.isVerified(status)) return 'Verified Visitor';
    if (RequestStatus.isFlagged(status)) return 'Unverified Visitor';
    return 'Visitor Entry';
  }

  String _activityStatusLabel(String status) {
    switch (status.toLowerCase().replaceAll('-', '_')) {
      case 'face_match':
      case 'face_verified':
        return 'FACE VERIFIED';
      case 'otp_verified':
        return 'OTP VERIFIED';
      case 'face_no_match':
      case 'rejected':
        return 'NO FACE MATCH';
      case 'no_registered_faces':
        return 'NO REGISTERED FACES';
      case 'unregistered_alert':
        return 'UNVERIFIED VISITOR';
      default:
        return status.replaceAll('_', ' ').toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: const Text("Today's Activity"),
        centerTitle: true,
        backgroundColor: _blue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('requests')
            .where(
              'createdAt',
              isGreaterThanOrEqualTo: Timestamp.fromDate(start),
            )
            .where(
              'createdAt',
              isLessThan: Timestamp.fromDate(
                start.add(const Duration(days: 1)),
              ),
            )
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (_, s) {
          if (s.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Unable to load activity: ${s.error}',
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (s.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final records = s.data?.docs ?? [];
          if (records.isEmpty) {
            return const Center(child: Text('No gate activity today.'));
          }
          return ListView.builder(
            itemCount: records.length,
            itemBuilder: (_, i) {
              final d = records[i].data();
              final status = d['status']?.toString() ?? 'pending';
              final color = RequestStatus.isVerified(status)
                  ? Colors.green
                  : RequestStatus.isFlagged(status)
                  ? Colors.red
                  : Colors.orange;
              final created = (d['createdAt'] as Timestamp?)?.toDate();
              final time = created == null
                  ? ''
                  : TimeOfDay.fromDateTime(created).format(context);
              return ListTile(
                leading: Icon(Icons.circle, color: color),
                title: Text(
                  _activityTitle(d, status),
                ),
                subtitle: Text(
                  'Student: ${d['studentName'] ?? '--'}'
                  '${time.isEmpty ? '' : '  •  $time'}',
                ),
                trailing: Text(
                  _activityStatusLabel(status),
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
