import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel_community/excel_community.dart';
import 'package:file_saver/file_saver.dart';
import 'package:intl/intl.dart';

import 'request_status.dart';

class GateActivityExportService {
  static Future<int> exportAll() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('requests')
        .orderBy('createdAt', descending: true)
        .get();
    final docs = snapshot.docs;

    // Older request records may not have stored the roll number. Look it up
    // from the linked student record so those rows can still include the PIN.
    final studentIds = docs
        .map((doc) => doc.data()['studentId']?.toString())
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final students = <String, Map<String, dynamic>>{};
    await Future.wait(studentIds.map((id) async {
      final student = await FirebaseFirestore.instance
          .collection('students')
          .doc(id)
          .get();
      if (student.exists) students[id] = student.data() ?? {};
    }));

    final workbook = Excel.createExcel();
    final sheet = workbook['Gate Activity'];
    sheet.appendRow([
      TextCellValue('Student Name'),
      TextCellValue('Student PIN'),
      TextCellValue('Verification Status'),
      TextCellValue('Verification Method'),
      TextCellValue('Date and Time'),
      TextCellValue('Visitor Name'),
      TextCellValue('Relationship'),
      TextCellValue('Gatekeeper'),
    ]);

    for (final doc in docs) {
      final data = doc.data();
      final studentId = data['studentId']?.toString() ?? '';
      final student = students[studentId] ?? const <String, dynamic>{};
      final status = data['status']?.toString() ?? 'unknown';
      final timestamp = data['createdAt'];
      final dateTime = timestamp is Timestamp
          ? DateFormat('yyyy-MM-dd HH:mm:ss').format(timestamp.toDate())
          : 'Pending timestamp';
      final isVerified = RequestStatus.isVerified(status);
      final studentName = data['studentName']?.toString() ??
          student['studentName']?.toString() ?? '--';
      final pin = data['studentPin']?.toString() ??
          data['rollNumber']?.toString() ??
          student['rollNumber']?.toString() ?? '--';

      sheet.appendRow([
        TextCellValue(studentName),
        TextCellValue(pin),
        TextCellValue(isVerified ? 'Verified' : 'Not verified'),
        TextCellValue(data['method']?.toString() ?? '--'),
        TextCellValue(dateTime),
        TextCellValue(data['visitorName']?.toString() ?? '--'),
        TextCellValue(data['relationship']?.toString() ?? '--'),
        TextCellValue(data['gatekeeperEmail']?.toString() ??
            data['gatekeeperName']?.toString() ?? '--'),
      ]);
    }

    final encoded = workbook.encode();
    if (encoded == null) throw StateError('Could not create the Excel file.');
    final bytes = Uint8List.fromList(encoded);
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    await FileSaver.instance.saveFile(
      name: 'gate_activity_$stamp',
      bytes: bytes,
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
    return docs.length;
  }
}
