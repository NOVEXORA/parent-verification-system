import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'services/account_normalization.dart';
import 'services/college_directory.dart';

class RegistrationPage extends StatefulWidget {
  final String role;

  const RegistrationPage({super.key, required this.role});

  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();

  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final collegeEmailController = TextEditingController();

  bool hidePassword = true;
  bool hideConfirmPassword = true;
  bool isRegistering = false;

  bool _isValidEmail(String email) {
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    collegeEmailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 246, 251, 255),
      appBar: AppBar(
        title: Text("${widget.role} Registration"),
        centerTitle: true,
        backgroundColor: const Color.fromARGB(255, 3, 17, 78),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.person_add,
                      size: 70,
                      color: Color.fromARGB(255, 3, 17, 78),
                    ),

                    const SizedBox(height: 15),

                    const Text(
                      "Create Account",
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 30),

                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: "Full Name",
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),

                    const SizedBox(height: 18),

                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      textCapitalization: TextCapitalization.none,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: normalizeAccountRole(widget.role) == 'principal'
                            ? 'Contact Email (optional)'
                            : 'Email',
                        prefixIcon: Icon(Icons.email),
                      ),
                    ),

                    if (normalizeAccountRole(widget.role) == 'principal') ...[
                      const SizedBox(height: 18),
                      TextField(
                        controller: collegeEmailController,
                        keyboardType: TextInputType.emailAddress,
                        textCapitalization: TextCapitalization.none,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'College Email (sign-in email)',
                          prefixIcon: Icon(Icons.business_outlined),
                        ),
                      ),
                    ],

                    if (['principal', 'warden', 'gatekeeper'].contains(
                      normalizeAccountRole(widget.role),
                    )) ...[
                      const SizedBox(height: 18),
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'College',
                          prefixIcon: Icon(Icons.school_outlined),
                          border: OutlineInputBorder(),
                        ),
                        child: Text(
                          '${activeCollege.name} (${activeCollege.code})',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    TextField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: "Phone Number",
                        prefixIcon: Icon(Icons.phone),
                      ),
                    ),

                    const SizedBox(height: 18),

                    TextField(
                      controller: passwordController,
                      obscureText: hidePassword,
                      decoration: InputDecoration(
                        labelText: "Password",
                        prefixIcon: const Icon(Icons.lock),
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

                    const SizedBox(height: 18),

                    TextField(
                      controller: confirmPasswordController,
                      obscureText: hideConfirmPassword,
                      decoration: InputDecoration(
                        labelText: "Confirm Password",
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            hideConfirmPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              hideConfirmPassword = !hideConfirmPassword;
                            });
                          },
                        ),
                      ),
                    ),

                    const SizedBox(height: 30),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: isRegistering
                            ? null
                            : () async {
                                final isPrincipal =
                                    normalizeAccountRole(widget.role) == 'principal';
                                final email = normalizeAccountEmail(
                                  isPrincipal
                                      ? collegeEmailController.text
                                      : emailController.text,
                                );

                                if (!_isValidEmail(email)) {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Please enter a valid email address.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                if (isPrincipal &&
                                    email != bootstrapPrincipalEmail) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Principal registration is limited to $bootstrapPrincipalEmail for this deployment.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                if (passwordController.text !=
                                    confirmPasswordController.text) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Passwords do not match"),
                                    ),
                                  );
                                  return;
                                }

                                setState(() {
                                  isRegistering = true;
                                });

                                try {
                                  late final UserCredential userCredential;
                                  try {
                                    userCredential = await FirebaseAuth.instance
                                        .createUserWithEmailAndPassword(
                                          email: email,
                                          password: passwordController.text,
                                        );
                                  } on FirebaseAuthException catch (e) {
                                    if (e.code != 'email-already-in-use') rethrow;
                                    // Let an account whose Auth record was
                                    // created before its Firestore profile was
                                    // allowed finish profile setup with the
                                    // same credentials.
                                    userCredential = await FirebaseAuth.instance
                                        .signInWithEmailAndPassword(
                                          email: email,
                                          password: passwordController.text,
                                        );
                                  }

                                  final account = userCredential.user!;
                                  if (!account.emailVerified) {
                                    await account.sendEmailVerification();
                                  }

                                  // Warden/Gatekeeper accounts start pending until the
                                  // Principal approves them; Principal accounts skip this.
                                  final role = normalizeAccountRole(
                                    widget.role,
                                  );
                                  final needsApproval =
                                      role == 'warden' || role == 'gatekeeper';

                                  if (isPrincipal && !account.emailVerified) {
                                    await FirebaseAuth.instance.signOut();
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Verification email sent. Verify the Principal email, then log in to finish profile setup.',
                                        ),
                                        backgroundColor: Colors.orange,
                                      ),
                                    );
                                    Navigator.pop(context);
                                    return;
                                  }
                                  if (isPrincipal) {
                                    await account.getIdToken(true);
                                  }

                                  final userProfile = FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(account.uid);
                                  final existingProfile = await userProfile.get();
                                  final isNewProfile = !existingProfile.exists;

                                  await userProfile.set({
                                        'uid': account.uid,
                                        'name': nameController.text.trim(),
                                        'email': email,
                                        if (isPrincipal && emailController.text.trim().isNotEmpty)
                                          'contactEmail': normalizeAccountEmail(emailController.text),
                                        'phone': phoneController.text.trim(),
                                        'role': widget.role,
                                        if (['principal', 'warden', 'gatekeeper'].contains(role)) ...{
                                          'collegeName': activeCollege.name,
                                          'collegeCode': activeCollege.code,
                                        },
                                        if (isNewProfile)
                                          'createdAt': FieldValue.serverTimestamp(),
                                        if (needsApproval && isNewProfile) ...{
                                          'approvalStatus': 'pending',
                                          'requestedAt':
                                              FieldValue.serverTimestamp(),
                                        },
                                      }, SetOptions(merge: true));

                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        needsApproval
                                            ? "Registration successful. Verify your email, then wait for the Principal to approve your account before logging in."
                                            : account.emailVerified
                                                ? "Profile setup complete. You can now log in."
                                                : "Registration successful. Please verify your email before logging in.",
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );

                                  await FirebaseAuth.instance.signOut();

                                  if (!context.mounted) return;
                                  Navigator.pop(context);
                                } on FirebaseAuthException catch (e) {
                                  if (!context.mounted) return;
                                  final message =
                                      e.code == 'invalid-credential' ||
                                          e.code == 'wrong-password'
                                      ? 'This email already has an account, but the password does not match. Use Login > Forgot password to reset it, verify the email, then log in as Principal.'
                                      : e.code == 'email-already-in-use'
                                      ? 'This email already has an account. Use Login, or choose Forgot password if you cannot sign in.'
                                      : e.message ?? 'Registration failed.';
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(message)),
                                  );
                                } on FirebaseException catch (e) {
                                  final signedInUser =
                                      FirebaseAuth.instance.currentUser;
                                  if (signedInUser?.email?.toLowerCase() == email) {
                                    await FirebaseAuth.instance.signOut();
                                  }
                                  if (!context.mounted) return;
                                  final message = e.code == 'permission-denied' &&
                                          isPrincipal
                                      ? 'Firestore blocked the Principal profile. Confirm $bootstrapPrincipalEmail is allow-listed in the deployed rules for project pvsgmrp.'
                                      : e.code == 'permission-denied'
                                      ? 'Firestore blocked saving this profile. Check the deployed Firestore rules and try again.'
                                      : e.message ?? 'Could not save the account profile.';
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(message),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text("Something went wrong: $e"),
                                    ),
                                  );
                                } finally {
                                  if (mounted) {
                                    setState(() {
                                      isRegistering = false;
                                    });
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color.fromARGB(
                            255,
                            27,
                            41,
                            99,
                          ),
                          foregroundColor: const Color.fromARGB(
                            255,
                            255,
                            255,
                            255,
                          ),
                        ),
                        child: isRegistering
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color.fromARGB(104, 108, 76, 197),
                                ),
                              )
                            : const Text(
                                "REGISTER",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
