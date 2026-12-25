import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'parent_relative_page.dart';
import 'student_records_navigation.dart';
import 'services/phone_number.dart';
import 'services/student_catalog.dart';

class StudentRecordsPage extends StatefulWidget {
  const StudentRecordsPage({super.key});

  @override
  State<StudentRecordsPage> createState() => _StudentRecordsPageState();
}

class _StudentRecordsPageState extends State<StudentRecordsPage> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  final List<String> _departments = ['All', ...allowedStudentBranches];

  final List<String> _years = ['All', '1st Year', '2nd Year', '3rd Year'];

  final List<String> _relationships = [
    'All',
    'Father',
    'Mother',
    'Guardian',
    'Relative',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilter(Map<String, dynamic> data) {
    final q = _searchQuery.trim().toLowerCase();

    final studentName = data['studentName']?.toString().toLowerCase() ?? '';
    final department =
        canonicalStudentBranch(data['department']?.toString())?.toLowerCase() ??
        '';
    final rollNumber = data['rollNumber']?.toString().toLowerCase() ?? '';
    final email = data['email']?.toString().toLowerCase() ?? '';
    final phone = data['phone']?.toString().toLowerCase() ?? '';
    final parentName = data['parentName']?.toString().toLowerCase() ?? '';
    final relationship = data['relationship']?.toString() ?? '';

    final matchesSearch = q.isEmpty
        ? true
        : studentName.contains(q) ||
              department.contains(q) ||
              rollNumber.contains(q) ||
              email.contains(q) ||
              phone.contains(q) ||
              parentName.contains(q) ||
              relationship.toLowerCase().contains(q);

    return matchesSearch;
  }

  String _yearAfterPromotion(String year) {
    switch (year) {
      case '1st Year':
        return '2nd Year';
      case '2nd Year':
        return '3rd Year';
      default:
        return year;
    }
  }

  Future<void> _promoteYearGroup(
    BuildContext context,
    String department,
    String year,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> students,
  ) async {
    if (year == '3rd Year') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('3rd Year is the final configured year.')),
      );
      return;
    }

    final nextYear = _yearAfterPromotion(year);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Promote Students'),
        content: Text(
          'Promote all ${students.length} students in $department, $year to $nextYear?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Promote All'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      for (var start = 0; start < students.length; start += 450) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (start + 450).clamp(0, students.length);
        for (final student in students.sublist(start, end)) {
          batch.update(student.reference, {'year': nextYear});
        }
        await batch.commit();
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${students.length} students promoted to $nextYear.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not promote the entire year group: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteYearGroup(
    BuildContext context,
    String department,
    String year,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> students,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Year Group?'),
        content: Text(
          'Permanently delete all ${students.length} student records in $department, $year and their registered parent/relative records? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete Year Group'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      for (final student in students) {
        final visitors = await student.reference
            .collection('approvedVisitors')
            .get();
        for (var start = 0; start < visitors.docs.length; start += 450) {
          final batch = FirebaseFirestore.instance.batch();
          final end = (start + 450).clamp(0, visitors.docs.length);
          for (final visitor in visitors.docs.sublist(start, end)) {
            batch.delete(visitor.reference);
          }
          await batch.commit();
        }
      }

      for (final student in students) {
        await deleteStudentAndReleasePin(
          firestore: FirebaseFirestore.instance,
          studentId: student.id,
        );
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Deleted ${students.length} students and their registered contacts.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not completely delete the year group. Some records may already be deleted: $error',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteStudent(
    BuildContext context,
    String docId,
    String studentName,
  ) async {
    try {
      await deleteStudentAndReleasePin(
        firestore: FirebaseFirestore.instance,
        studentId: docId,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Student record deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not delete the student: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showDeleteDialog(
    BuildContext context,
    String docId,
    String studentName,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Student'),
        content: Text('Delete $studentName? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _deleteStudent(context, docId, studentName);
            },
            child: Text('Delete', style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showStudentDetails(
    BuildContext context,
    String studentId,
    Map<String, dynamic> data,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Student Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('Name', data['studentName']),
              _detailRow('Roll Number', data['rollNumber']),
              _detailRow('Email', data['email']),
              _detailRow(
                'Parent Portal Email',
                data['parentEmailNormalized'] ?? data['parentEmail'],
              ),
              _detailRow('Phone', data['phone']),
              _detailRow('Department', data['department']),
              _detailRow('Year', data['year']),
              const SizedBox(height: 8),
              const Text(
                'Parent / Relative Contacts',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('students')
                    .doc(studentId)
                    .collection('approvedVisitors')
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text(
                      'Could not load contacts: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red),
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final contacts = snapshot.data?.docs ?? [];
                  if (contacts.isEmpty) {
                    final parentName = data['parentName']?.toString();
                    final relationship = data['relationship']?.toString();
                    final parentPhone = data['parentPhone']?.toString();
                    if ((parentName == null || parentName.isEmpty) &&
                        (parentPhone == null || parentPhone.isEmpty)) {
                      return const Text(
                        'No parent or relative contacts saved.',
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _detailRow('Name', parentName),
                        _detailRow('Relationship', relationship),
                        _detailRow('Phone', parentPhone),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: contacts.map((contact) {
                      final person = contact.data();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4F6FB),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  person['name']?.toString() ?? 'Contact',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  person['relationship']?.toString() ??
                                      'Relative',
                                ),
                                Text(
                                  'Phone: ${person['phone']?.toString() ?? '--'}',
                                ),
                                if ((person['email']?.toString() ?? '')
                                    .isNotEmpty)
                                  Text('Email: ${person['email']}'),
                                const SizedBox(height: 4),
                                Text(
                                  person['emailVerified'] == true
                                      ? 'Registered Parent ✓'
                                      : 'Registered Parent',
                                  style: TextStyle(
                                    color: person['emailVerified'] == true
                                        ? Colors.green.shade700
                                        : Colors.green.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  void _addParentOrRelative(String studentId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ParentRelativePage(studentId: studentId),
      ),
    );
  }

  Widget _detailRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        "$label: ${value ?? '--'}",
        style: const TextStyle(fontSize: 15),
      ),
    );
  }

  Future<void> _showEditDialog(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final studentNameController = TextEditingController(
      text: data['studentName']?.toString() ?? '',
    );
    final rollNumberController = TextEditingController(
      text: data['rollNumber']?.toString() ?? '',
    );
    final emailController = TextEditingController(
      text: data['email']?.toString() ?? '',
    );
    final phoneController = TextEditingController(
      text: data['phone']?.toString() ?? '',
    );
    final parentNameController = TextEditingController(
      text: data['parentName']?.toString() ?? '',
    );
    final parentPhoneController = TextEditingController(
      text: data['parentPhone']?.toString() ?? '',
    );
    final parentEmailController = TextEditingController(
      text:
          (data['parentEmail'] ?? data['parentEmailNormalized'])?.toString() ??
          '',
    );

    // Null when the stored value isn't one of the dropdown options, so
    // saving an edit never silently overwrites it with a made-up default.
    String? selectedDepartment =
        _departments.contains(
          canonicalStudentBranch(data['department']?.toString()),
        )
        ? canonicalStudentBranch(data['department']?.toString())
        : null;

    String selectedYear = _years.contains(data['year']?.toString())
        ? data['year'].toString()
        : '1st Year';

    String? selectedRelationship =
        _relationships.contains(data['relationship']?.toString())
        ? data['relationship'].toString()
        : null;

    bool parentFaceRegistered = data['parentFaceRegistered'] == true;

    InputDecoration deco(String label) {
      return InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xFFF4F6FB),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      );
    }

    Widget gap() => const SizedBox(height: 12);

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              scrollable: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Edit Student',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: studentNameController,
                        decoration: deco('Student Name'),
                      ),
                      gap(),
                      TextField(
                        controller: rollNumberController,
                        decoration: deco('Roll Number'),
                      ),
                      gap(),
                      TextField(
                        controller: emailController,
                        decoration: deco('Email'),
                      ),
                      gap(),
                      TextField(
                        controller: phoneController,
                        decoration: deco('Phone'),
                      ),
                      gap(),
                      DropdownButtonFormField<String>(
                        initialValue: selectedDepartment,
                        decoration: deco('Department'),
                        items: _departments
                            .where((d) => d != 'All')
                            .map(
                              (dept) => DropdownMenuItem(
                                value: dept,
                                child: Text(dept),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => selectedDepartment = value);
                          }
                        },
                      ),
                      gap(),
                      DropdownButtonFormField<String>(
                        initialValue: selectedYear,
                        decoration: deco('Year'),
                        items: _years
                            .where((y) => y != 'All')
                            .map(
                              (year) => DropdownMenuItem(
                                value: year,
                                child: Text(year),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => selectedYear = value);
                          }
                        },
                      ),
                      gap(),
                      TextField(
                        controller: parentNameController,
                        decoration: deco('Parent Name'),
                      ),
                      gap(),
                      DropdownButtonFormField<String>(
                        initialValue: selectedRelationship,
                        decoration: deco('Relationship'),
                        items: _relationships
                            .where((r) => r != 'All')
                            .map(
                              (rel) => DropdownMenuItem(
                                value: rel,
                                child: Text(rel),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => selectedRelationship = value);
                          }
                        },
                      ),
                      gap(),
                      TextField(
                        controller: parentPhoneController,
                        decoration: deco('Parent Phone'),
                      ),
                      gap(),
                      TextField(
                        controller: parentEmailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: deco('Parent Email (Parent Portal login)'),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: parentFaceRegistered,
                        title: Text('Parent Face Registered'),
                        onChanged: (value) {
                          setDialogState(() => parentFaceRegistered = value);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actionsPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (selectedDepartment == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Select one of the five supported branches.',
                          ),
                        ),
                      );
                      return;
                    }
                    if (studentNameController.text.trim().isEmpty ||
                        rollNumberController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Student name and roll number are required.',
                          ),
                        ),
                      );
                      return;
                    }
                    final parentEmail = parentEmailController.text
                        .trim()
                        .toLowerCase();
                    if (parentEmail.isNotEmpty &&
                        !RegExp(
                          r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                        ).hasMatch(parentEmail)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Enter a valid parent email address.'),
                        ),
                      );
                      return;
                    }
                    try {
                      final parentPhone = parentPhoneController.text.trim();
                      final parentPhoneE164 = parentPhone.isEmpty
                          ? null
                          : normalizePhoneNumber(parentPhone);
                      await updateStudentWithUniquePin(
                        firestore: FirebaseFirestore.instance,
                        studentId: docId,
                        previousPin: data['rollNumber']?.toString() ?? '',
                        newPin: rollNumberController.text,
                        studentData: {
                          'studentName': studentNameController.text.trim(),
                          'rollNumber': rollNumberController.text.trim(),
                          'email': emailController.text.trim(),
                          'phone': phoneController.text.trim(),
                          'department': selectedDepartment,
                          'year': selectedYear,
                          'parentName': parentNameController.text.trim(),
                          'relationship': selectedRelationship,
                          'parentPhone': parentPhone,
                          'parentPhoneE164': parentPhoneE164,
                          'parentEmail': parentEmail,
                          'parentEmailNormalized': parentEmail,
                          'parentFaceRegistered': parentFaceRegistered,
                        },
                      );

                      final studentName = studentNameController.text.trim();
                      final visitorSnapshots = await FirebaseFirestore.instance
                          .collection('students')
                          .doc(docId)
                          .collection('approvedVisitors')
                          .where('primaryContact', isEqualTo: true)
                          .limit(1)
                          .get();

                      final batch = FirebaseFirestore.instance.batch();
                      if (visitorSnapshots.docs.isNotEmpty) {
                        final primaryVisitor = visitorSnapshots.docs.first;
                        batch.update(primaryVisitor.reference, {
                          'name': parentNameController.text.trim(),
                          'relationship': selectedRelationship,
                          'phone': parentPhone,
                          'phoneE164': parentPhoneE164,
                          'email': parentEmail,
                          'emailVerified': true,
                          'verificationStatus': 'registered',
                        });
                      }

                      final registrations = await FirebaseFirestore.instance
                          .collection('parentEmails')
                          .where('studentId', isEqualTo: docId)
                          .get();

                      QueryDocumentSnapshot<Map<String, dynamic>>?
                      primaryRegistration;
                      final visitorId = visitorSnapshots.docs.isNotEmpty
                          ? visitorSnapshots.docs.first.id
                          : null;
                      for (final registration in registrations.docs) {
                        final registrationData = registration.data();
                        batch.update(registration.reference, {
                          'studentName': studentName,
                        });
                        if (visitorId != null &&
                            registrationData['visitorId'] == visitorId) {
                          primaryRegistration = registration;
                        }
                      }

                      if (visitorSnapshots.docs.isNotEmpty &&
                          parentEmail.isNotEmpty) {
                        final parentEmailRef = FirebaseFirestore.instance
                            .collection('parentEmails')
                            .doc(
                              '${base64Url.encode(utf8.encode(parentEmail)).replaceAll('=', '')}_${docId}_${visitorSnapshots.docs.first.id}',
                            );
                        batch.set(parentEmailRef, {
                          'emailNormalized': parentEmail,
                          'studentId': docId,
                          'studentName': studentName,
                          'visitorId': visitorSnapshots.docs.first.id,
                          'visitorName': parentNameController.text.trim(),
                          'relationship': selectedRelationship,
                          'verified': true,
                          'createdAt':
                              primaryRegistration?.data()['createdAt'] ??
                              FieldValue.serverTimestamp(),
                        });

                        final oldEmail =
                            primaryRegistration
                                ?.data()['emailNormalized']
                                ?.toString()
                                .trim()
                                .toLowerCase() ??
                            '';
                        if (oldEmail.isNotEmpty && oldEmail != parentEmail) {
                          batch.delete(primaryRegistration!.reference);
                          final oldEmailRegistrations = await FirebaseFirestore
                              .instance
                              .collection('parentEmails')
                              .where('emailNormalized', isEqualTo: oldEmail)
                              .get();
                          final otherRegistrations = oldEmailRegistrations.docs
                              .where((doc) => doc.id != primaryRegistration!.id)
                              .isEmpty;
                          if (otherRegistrations) {
                            batch.delete(
                              FirebaseFirestore.instance
                                  .collection('parentEmailLookup')
                                  .doc(
                                    sha256
                                        .convert(utf8.encode(oldEmail))
                                        .toString(),
                                  ),
                            );
                          }
                        }
                        batch.set(
                          FirebaseFirestore.instance
                              .collection('parentEmailLookup')
                              .doc(
                                sha256
                                    .convert(utf8.encode(parentEmail))
                                    .toString(),
                              ),
                          {'registered': true},
                        );
                      }

                      await batch.commit();

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Student updated successfully'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }

                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Could not update the student: $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  child: Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: Text('Student Records'),
        centerTitle: true,
        backgroundColor: const Color(0xFF1D2B64),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
              decoration: InputDecoration(
                hintText: 'Search by name, roll number, email...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('students')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red),
                    ),
                  );
                }

                final allDocs =
                    snapshot.data?.docs ??
                    <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                final grouped =
                    <
                      String,
                      Map<
                        String,
                        List<QueryDocumentSnapshot<Map<String, dynamic>>>
                      >
                    >{};
                for (final doc in allDocs) {
                  final data = doc.data();
                  final branch = canonicalStudentBranch(
                    data['department']?.toString(),
                  );
                  if (branch == null) continue;
                  final year = data['year']?.toString().trim();
                  grouped
                      .putIfAbsent(branch, () => {})
                      .putIfAbsent(
                        year == null || year.isEmpty ? '--' : year,
                        () => [],
                      )
                      .add(doc);
                }

                final visibleBranches = grouped.entries.where((branch) {
                  return branch.value.values.any(
                    (students) =>
                        students.any((doc) => _matchesFilter(doc.data())),
                  );
                }).toList()..sort((a, b) => a.key.compareTo(b.key));

                if (visibleBranches.isEmpty) {
                  return Center(
                    child: Text(
                      'No student records found',
                      style: const TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  );
                }

                final visibleYearGroups = <String, StudentYearGroups>{
                  for (final branch in visibleBranches)
                    branch.key: branch.value,
                };

                return BranchRecordsPage(
                  yearGroups: visibleYearGroups,
                  yearOrder: _years,
                  onPromote: _promoteYearGroup,
                  onDeleteYear: _deleteYearGroup,
                  onView: (context, student) =>
                      _showStudentDetails(context, student.id, student.data()),
                  onEdit: (context, student) =>
                      _showEditDialog(context, student.id, student.data()),
                  onAddContact: (student) => _addParentOrRelative(student.id),
                  onDeleteStudent: (context, student) => _showDeleteDialog(
                    context,
                    student.id,
                    student.data()['studentName']?.toString() ?? '--',
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
