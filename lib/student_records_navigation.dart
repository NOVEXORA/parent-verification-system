import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

typedef StudentYearGroups =
    Map<String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>;

typedef StudentRecordAction =
    void Function(
      BuildContext context,
      QueryDocumentSnapshot<Map<String, dynamic>> student,
    );

typedef StudentContactAction =
    void Function(QueryDocumentSnapshot<Map<String, dynamic>> student);

typedef StudentYearAction =
    Future<void> Function(
      BuildContext context,
      String department,
      String year,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> students,
    );

class BranchRecordsPage extends StatelessWidget {
  const BranchRecordsPage({
    super.key,
    required this.yearGroups,
    required this.yearOrder,
    required this.onPromote,
    required this.onDeleteYear,
    required this.onView,
    required this.onEdit,
    required this.onAddContact,
    required this.onDeleteStudent,
  });

  final Map<String, StudentYearGroups> yearGroups;
  final List<String> yearOrder;
  final StudentYearAction onPromote;
  final StudentYearAction onDeleteYear;
  final StudentRecordAction onView;
  final StudentRecordAction onEdit;
  final StudentContactAction onAddContact;
  final StudentRecordAction onDeleteStudent;

  int _studentCount(StudentYearGroups groups) =>
      groups.values.fold(0, (total, students) => total + students.length);

  @override
  Widget build(BuildContext context) {
    final branches = yearGroups.keys.toList()..sort();
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: branches.length,
      itemBuilder: (context, index) {
        final branch = branches[index];
        final groups = yearGroups[branch]!;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const Icon(
              Icons.account_balance_outlined,
              color: Color(0xFF1D2B64),
              size: 32,
            ),
            title: Text(
              branch,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('${_studentCount(groups)} students'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => YearRecordsPage(
                  department: branch,
                  yearGroups: groups,
                  yearOrder: yearOrder,
                  onPromote: onPromote,
                  onDeleteYear: onDeleteYear,
                  onView: onView,
                  onEdit: onEdit,
                  onAddContact: onAddContact,
                  onDeleteStudent: onDeleteStudent,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class YearRecordsPage extends StatelessWidget {
  const YearRecordsPage({
    super.key,
    required this.department,
    required this.yearGroups,
    required this.yearOrder,
    required this.onPromote,
    required this.onDeleteYear,
    required this.onView,
    required this.onEdit,
    required this.onAddContact,
    required this.onDeleteStudent,
  });

  final String department;
  final StudentYearGroups yearGroups;
  final List<String> yearOrder;
  final StudentYearAction onPromote;
  final StudentYearAction onDeleteYear;
  final StudentRecordAction onView;
  final StudentRecordAction onEdit;
  final StudentContactAction onAddContact;
  final StudentRecordAction onDeleteStudent;

  @override
  Widget build(BuildContext context) {
    final years = yearGroups.keys.toList()
      ..sort((a, b) {
        final aIndex = yearOrder.indexOf(a);
        final bIndex = yearOrder.indexOf(b);
        if (aIndex < 0 && bIndex < 0) return a.compareTo(b);
        if (aIndex < 0) return 1;
        if (bIndex < 0) return -1;
        return aIndex.compareTo(bIndex);
      });

    return Scaffold(
      appBar: AppBar(
        title: Text(department),
        backgroundColor: const Color(0xFF1D2B64),
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: years.length,
        itemBuilder: (context, index) {
          final year = years[index];
          final students = yearGroups[year]!;
          final canPromote = year == '1st Year' || year == '2nd Year';
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              leading: const Icon(
                Icons.school_outlined,
                color: Color(0xFF1D2B64),
                size: 30,
              ),
              title: Text(
                year,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('${students.length} students'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: canPromote ? 'Promote all students' : 'Final year',
                    onPressed: canPromote
                        ? () => onPromote(context, department, year, students)
                        : null,
                    icon: const Icon(
                      Icons.arrow_upward,
                      color: Color(0xFF1D2B64),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete all students in this year',
                    onPressed: () =>
                        onDeleteYear(context, department, year, students),
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => YearStudentRecordsPage(
                    department: department,
                    year: year,
                    students: students,
                    onView: onView,
                    onEdit: onEdit,
                    onAddContact: onAddContact,
                    onDeleteStudent: onDeleteStudent,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class YearStudentRecordsPage extends StatelessWidget {
  const YearStudentRecordsPage({
    super.key,
    required this.department,
    required this.year,
    required this.students,
    required this.onView,
    required this.onEdit,
    required this.onAddContact,
    required this.onDeleteStudent,
  });

  final String department;
  final String year;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> students;
  final StudentRecordAction onView;
  final StudentRecordAction onEdit;
  final StudentContactAction onAddContact;
  final StudentRecordAction onDeleteStudent;

  @override
  Widget build(BuildContext context) {
    final sortedStudents = [...students]
      ..sort((a, b) {
        final nameA = a.data()['studentName']?.toString() ?? '';
        final nameB = b.data()['studentName']?.toString() ?? '';
        return nameA.toLowerCase().compareTo(nameB.toLowerCase());
      });

    return Scaffold(
      appBar: AppBar(
        title: Text('$year Students'),
        backgroundColor: const Color(0xFF1D2B64),
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: sortedStudents.length,
        itemBuilder: (context, index) {
          final student = sortedStudents[index];
          final data = student.data();
          final name = data['studentName']?.toString() ?? '--';
          final pin = data['rollNumber']?.toString() ?? '--';
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF1D2B64),
                child: Icon(Icons.person, color: Colors.white),
              ),
              title: Text(name),
              subtitle: Text('PIN: $pin • $department'),
              onTap: () => onView(context, student),
              trailing: PopupMenuButton<String>(
                onSelected: (action) {
                  switch (action) {
                    case 'view':
                      onView(context, student);
                    case 'edit':
                      onEdit(context, student);
                    case 'add_contact':
                      onAddContact(student);
                    case 'delete':
                      onDeleteStudent(context, student);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'view', child: Text('View')),
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                    value: 'add_contact',
                    child: Text('Add Parent / Relative'),
                  ),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
