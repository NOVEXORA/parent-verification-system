import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'gatekeeper.dart';
import 'warden.dart';
import 'principal_page.dart';

import 'staff_approval_service.dart';
import 'services/account_normalization.dart';
import 'services/college_directory.dart';
import 'forgot_password_page.dart';

class LoginPage extends StatefulWidget {
  final String role;

  const LoginPage({super.key, required this.role});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final emailFocusNode = FocusNode();
  final passwordController = TextEditingController();
  List<String> recentEmails = [];

  bool isLoading = false;
  bool hidePassword = true;

  // Role-scoped key — each role's login screen only ever sees its own
  // recently-used emails, never another role's (e.g. Principal never sees
  // a Warden's email in the autocomplete, and vice versa).
  String get _recentEmailsKey => 'recent_login_emails_${widget.role}';

  @override
  void initState() {
    super.initState();
    _loadRecentEmails();
  }

  Future<void> _loadRecentEmails() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      recentEmails = preferences.getStringList(_recentEmailsKey) ?? [];
    });
  }

  Future<void> _rememberEmail(String email) async {
    final preferences = await SharedPreferences.getInstance();
    final updatedEmails = [
      email,
      ...recentEmails.where((savedEmail) => savedEmail != email),
    ].take(5).toList();

    await preferences.setStringList(_recentEmailsKey, updatedEmails);
    if (!mounted) return;
    setState(() {
      recentEmails = updatedEmails;
    });
  }

  Future<void> login() async {
    // OLD
    if (emailController.text.trim().isEmpty ||
        passwordController.text.isEmpty) {
      _showMessage('Please enter email and password.', Colors.red);
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final UserCredential credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: normalizeAccountEmail(emailController.text),
            password: passwordController.text,
          );

      User? user = credential.user;

      if (user == null) {
        throw Exception('User login failed.');
      }

      await user.reload();
      user = FirebaseAuth.instance.currentUser;

      if (user == null || !user.emailVerified) {
        await FirebaseAuth.instance.signOut();
        _showMessage(
          'Please verify your email before logging in. Check your inbox.',
          Colors.red,
        );
        return;
      }
      await user.getIdToken(true);

      await _rememberEmail(normalizeAccountEmail(emailController.text));

      // ====================== ROLE CHECK ======================
      final users = FirebaseFirestore.instance.collection('users');
      Map<String, dynamic>? data;
      var shouldRecoverProfile = false;
      try {
        final userDoc = await users.doc(user.uid).get();
        data = userDoc.data();
        shouldRecoverProfile = data == null;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        // Recovery runs in a callable function so it does not require giving
        // clients permission to query every user's profile.
        shouldRecoverProfile = true;
      }

      if (shouldRecoverProfile) {
        final accountEmail = normalizeAccountEmail(
          user.email ?? emailController.text,
        );
        final isBootstrapPrincipal =
            accountEmail == bootstrapPrincipalEmail;
        List<QueryDocumentSnapshot<Map<String, dynamic>>> matchingProfiles = [];
        try {
          final matches = await users
              .where('email', isEqualTo: accountEmail)
              .limit(2)
              .get();
          matchingProfiles = matches.docs.where((doc) {
            final profileEmail = doc.data()['email']?.toString() ?? '';
            return normalizeAccountEmail(profileEmail) == accountEmail;
          }).toList();
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied' || !isBootstrapPrincipal) rethrow;
        }

        if (matchingProfiles.length > 1) {
          await FirebaseAuth.instance.signOut();
          _showMessage(
            'Multiple profiles use this email. Ask an administrator to resolve the duplicate profiles.',
            Colors.red,
          );
          return;
        }

        if (matchingProfiles.length == 1 || isBootstrapPrincipal) {
          final recoveredProfile = matchingProfiles.isNotEmpty
              ? matchingProfiles.single.data()
              : <String, dynamic>{
                  'name': 'Principal',
                  'phone': '',
                  'createdAt': FieldValue.serverTimestamp(),
                };
          final recoveredPrincipal = isBootstrapPrincipal ||
              normalizeAccountRole(
                    recoveredProfile['role']?.toString() ?? '',
                  ) ==
                  'principal';
          final profileToWrite = <String, dynamic>{
            ...recoveredProfile,
            'uid': user.uid,
            'email': accountEmail,
            if (recoveredPrincipal) ...{
              'role': 'Principal',
              'collegeCode': activeCollegeCode,
              'collegeName': activeCollegeName,
            },
          };
          try {
            await users.doc(user.uid).set(profileToWrite, SetOptions(merge: true));
            data = profileToWrite;
          } on FirebaseException catch (e) {
            if (e.code != 'permission-denied') rethrow;
            await FirebaseAuth.instance.signOut();
            _showMessage(
              recoveredPrincipal
                  ? 'Principal profile setup was blocked. Confirm $bootstrapPrincipalEmail is allow-listed in the deployed rules for project pvsgmrp.'
                  : 'Profile recovery was blocked by Firestore rules. Ask an administrator to restore the profile and check the deployed rules.',
              Colors.red,
            );
            return;
          }
        }
      }

      if (data == null) {
        await FirebaseAuth.instance.signOut();
        _showMessage(
          'Your verified account has no matching user profile. Contact your administrator to restore the account profile.',
          Colors.red,
        );
        return;
      }

      final firestoreRole = data['role']?.toString();

      if (firestoreRole == null ||
          normalizeAccountRole(firestoreRole) !=
              normalizeAccountRole(widget.role)) {
        await FirebaseAuth.instance.signOut();
        _showMessage(
          'You are not authorized to login as ${widget.role}.',
          Colors.red,
        );
        return;
      }
      // ==================== END ROLE CHECK =====================

      // =============== PRINCIPAL APPROVAL CHECK (Warden/Gatekeeper only) ===============
      final normalizedRole = normalizeAccountRole(widget.role);
      if (normalizedRole == 'warden' || normalizedRole == 'gatekeeper') {
        final String approvalStatus = normalizeAccountStatus(
          StaffApprovalService.resolveApprovalStatus(data),
        );

        if (approvalStatus == 'pending') {
          await FirebaseAuth.instance.signOut();
          _showMessage(
            'Your account is waiting for the Principal to approve access.',
            Color(0xFFFF9800),
          );
          return;
        }

        if (approvalStatus == 'rejected') {
          await FirebaseAuth.instance.signOut();
          _showMessage(
            'Your access request was rejected by the Principal.',
            Colors.red,
          );
          return;
        }
      }
      // =============== END PRINCIPAL APPROVAL CHECK =============================

      try {
        await FirebaseFirestore.instance.collection('login_logs').add({
          'uid': user.uid,
          'email': user.email,
          'role': widget.role,
          'loginTime': FieldValue.serverTimestamp(),
        });
      } on FirebaseException catch (e) {
        // Audit logging should not prevent an otherwise valid login.
        if (e.code != 'permission-denied') rethrow;
      }

      if (!mounted) return;

      _showMessage('${widget.role} login successful', Colors.green);

      if (normalizeAccountRole(widget.role) == 'principal') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const PrincipalDashboard()),
        );
      } else if (normalizeAccountRole(widget.role) == 'gatekeeper') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const Gatekeeper()),
        );
      } else if (normalizeAccountRole(widget.role) == 'warden') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const Warden()),
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Login failed.';

      if (e.code == 'user-not-found') {
        message = 'No account found for this email.';
      } else if (e.code == 'wrong-password') {
        message = 'Incorrect password.';
      } else if (e.code == 'invalid-credential') {
        message = 'Invalid email or password.';
      } else if (e.code == 'invalid-email') {
        message = 'Invalid email address.';
      } else if (e.code == 'user-disabled') {
        message = 'This account has been disabled.';
      } else if (e.code == 'too-many-requests') {
        message = 'Too many attempts. Please try again later.';
      } else if (e.code == 'network-request-failed') {
        message = 'Network error. Please check your connection.';
      }

      _showMessage(message, Colors.red);
    } catch (e) {
      _showMessage('Something went wrong: $e', Colors.red);
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void _showMessage(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  @override
  void dispose() {
    emailController.dispose();
    emailFocusNode.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      body: Column(
        children: [
          // NAVY BLUE HEADER
          Container(
            width: double.infinity,
            height: 220,
            decoration: const BoxDecoration(color: Color(0xFF1D2B64)),
            child: SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Image.asset(
                        'assets/images/home.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    '${widget.role} Login',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 450),
                  child: Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        children: [
                          const SizedBox(height: 10),

                          LayoutBuilder(
                            builder: (context, constraints) {
                              return RawAutocomplete<String>(
                                textEditingController: emailController,
                                focusNode: emailFocusNode,
                                optionsBuilder: (textEditingValue) {
                                  final query = textEditingValue.text
                                      .trim()
                                      .toLowerCase();

                                  if (query.isEmpty) return recentEmails;

                                  return recentEmails.where(
                                    (email) =>
                                        email.toLowerCase().contains(query),
                                  );
                                },
                                fieldViewBuilder:
                                    (
                                      context,
                                      controller,
                                      focusNode,
                                      onFieldSubmitted,
                                    ) {
                                      return TextField(
                                        controller: controller,
                                        focusNode: focusNode,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textCapitalization:
                                            TextCapitalization.none,
                                        autocorrect: false,
                                        onSubmitted: (_) => onFieldSubmitted(),
                                        decoration: const InputDecoration(
                                          labelText: 'Email',
                                          prefixIcon: Icon(
                                            Icons.email_outlined,
                                          ),
                                        ),
                                      );
                                    },
                                optionsViewBuilder:
                                    (context, onSelected, options) {
                                      return Align(
                                        alignment: Alignment.topLeft,
                                        child: Material(
                                          elevation: 4,
                                          child: SizedBox(
                                            width: constraints.maxWidth,
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxHeight: 100,
                                              ),
                                              child: ListView.builder(
                                                padding: EdgeInsets.zero,
                                                shrinkWrap: true,
                                                itemCount: options.length,
                                                itemBuilder: (context, index) {
                                                  final email = options
                                                      .elementAt(index);

                                                  return ListTile(
                                                    leading: const Icon(
                                                      Icons.history,
                                                    ),
                                                    title: Text(email),
                                                    onTap: () =>
                                                        onSelected(email),
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                onSelected: (email) =>
                                    emailController.text = email,
                              );
                            },
                          ),

                          const SizedBox(height: 18),

                          TextField(
                            controller: passwordController,
                            obscureText: hidePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  hidePassword
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                onPressed: () {
                                  setState(() {
                                    hidePassword = !hidePassword;
                                  });
                                },
                              ),
                            ),
                          ),

                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: isLoading
                                  ? null
                                  : () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const ForgotPasswordPage(),
                                        ),
                                      ),
                              child: const Text('Forgot password?'),
                            ),
                          ),

                          const SizedBox(height: 8),

                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : login,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1D2B64),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      width: 23,
                                      height: 23,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'LOGIN',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
