import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'parent_login_page.dart';

const _navy = Color(0xFF1D2B64);

class ParentHomePage extends StatelessWidget {
  final String parentEmail;
  const ParentHomePage({super.key, required this.parentEmail});

  Future<void> _signOut(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ParentLoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: const Text('Parent Portal'),
        centerTitle: true,
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => _signOut(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              'Signed in as $parentEmail',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(child: _OtpList(parentEmail: parentEmail)),
        ],
      ),
    );
  }
}

class _OtpList extends StatelessWidget {
  final String parentEmail;
  const _OtpList({required this.parentEmail});

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('otpRequests')
        .where('parentEmailNormalized', isEqualTo: parentEmail)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Unable to load requests: ${snapshot.error}',
                style: const TextStyle(color: Colors.red, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No pending OTP requests.\nA code appears here when the gate needs your confirmation.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final d = docs[i].data();
            final expiresAt = (d['expiresAt'] as Timestamp?)?.toDate();
            final expired =
                expiresAt != null && DateTime.now().isAfter(expiresAt);

            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d['studentName'] ?? '--'}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Visitor: ${d['visitorName'] ?? '--'}',
                      style: const TextStyle(color: _navy),
                    ),
                    if ((d['relationship']?.toString() ?? '').isNotEmpty)
                      Text('Relationship: ${d['relationship']}'),
                    const SizedBox(height: 14),
                    if (expired)
                      const Text(
                        'This code has expired.',
                        style: TextStyle(color: Colors.red),
                      )
                    else
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: _navy,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${d['code'] ?? '------'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 8,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Text(
                      'Read this code to the Gatekeeper only if you are expecting this visitor. It is valid for 5 minutes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
