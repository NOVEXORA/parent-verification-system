// lib/gatekeeper.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'gate_keeper_verify_page.dart';
import 'homepage.dart';
import 'services/request_status.dart';
import 'staff_profile_page.dart';

const _blue = Color(0xFF1D2B64);

class Gatekeeper extends StatefulWidget {
  const Gatekeeper({super.key});

  @override
  State<Gatekeeper> createState() => _GatekeeperState();
}

class _GatekeeperState extends State<Gatekeeper> {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);

    final todayRequests = FirebaseFirestore.instance
        .collection('requests')
        .where(
          'createdAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
        )
        .where(
          'createdAt',
          isLessThan: Timestamp.fromDate(
            startOfDay.add(const Duration(days: 1)),
          ),
        )
        .snapshots();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: const Text('Gatekeeper Dashboard'),
        centerTitle: true,
        backgroundColor: _blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle),
            tooltip: 'My Profile',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StaffProfilePage()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: () async {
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
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _blue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.camera_alt_outlined),
        label: const Text('Verify Visitor'),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const GatekeeperVerifyPage()),
          );
        },
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: todayRequests,
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? [];
            final total = docs.length;
            final verified = docs
                .where(
                  (d) =>
                      RequestStatus.isVerified(d.data()['status']?.toString()),
                )
                .length;
            final rejected = docs
                .where(
                  (d) =>
                      RequestStatus.isFlagged(d.data()['status']?.toString()),
                )
                .length;

            return Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _dashboardCard(
                        "Today's Visitors",
                        '$total',
                        Icons.people,
                        Color(0xFF0F52BA),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dashboardCard(
                        'Verified',
                        '$verified',
                        Icons.verified,
                        Colors.green,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dashboardCard(
                        'Flagged',
                        '$rejected',
                        Icons.cancel,
                        const Color.fromARGB(255, 79, 7, 2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Recent Activity',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1D2B64),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: docs.isEmpty
                      ? Center(
                          child: Text(
                            'No visitors scanned today yet.',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        )
                      : ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final d = docs[docs.length - 1 - index]
                                .data(); // newest first
                            final status = d['status']?.toString() ?? 'pending';
                            final color = RequestStatus.isVerified(status)
                                ? Colors.green
                                : RequestStatus.isFlagged(status)
                                ? Colors.orange
                                : Colors.red;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: Icon(
                                  Icons.circle,
                                  color: color,
                                  size: 14,
                                ),
                                title: Text(
                                  d['visitorName']?.toString() ?? 'Visitor',
                                ),
                                subtitle: Text(
                                  'Student: ${d['studentName'] ?? '--'} • ${((d['matchScore'] ?? 0) * 100).toStringAsFixed(0)}% match',
                                ),
                                trailing: Text(
                                  status.toUpperCase(),
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _dashboardCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 36),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
