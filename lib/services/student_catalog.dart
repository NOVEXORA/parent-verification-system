import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Branch names shown for student registration and Warden records.
const allowedStudentBranches = <String>[
  'Artificial Intelligence (AI)',
  'Computer Science & Engineering (CSE)',
  'Electronics & Communication Engineering (ECE)',
  'Electronics & Instrumentation Engineering (EIE)',
  'Semiconductor Technology Engineering (STE)',
];

String? canonicalStudentBranch(String? value) {
  final normalized = value?.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (normalized == null || normalized.isEmpty) return null;

  if (normalized == 'cse' ||
      normalized == 'computer science' ||
      normalized == 'computer science and engineering' ||
      normalized == 'computer science & engineering (cse)') {
    return allowedStudentBranches[1];
  }
  if (normalized.contains('artificial intelligence')) {
    return allowedStudentBranches[0];
  }
  if (normalized.contains('electronics') &&
      normalized.contains('communication')) {
    return allowedStudentBranches[2];
  }
  if (normalized.contains('electronics') &&
      normalized.contains('instrumentation')) {
    return allowedStudentBranches[3];
  }
  if (normalized.contains('semiconductor')) return allowedStudentBranches[4];
  return null;
}

String normalizeStudentPin(String pin) =>
    pin.trim().replaceAll(RegExp(r'\s+'), '').toUpperCase();

String _pinReservationId(String normalizedPin) =>
    base64Url.encode(utf8.encode(normalizedPin)).replaceAll('=', '');

/// Claims a PIN and writes the student in one transaction. The preflight scan
/// also catches legacy student records created before PIN reservations existed.
Future<void> createStudentWithUniquePin({
  required FirebaseFirestore firestore,
  required String studentId,
  required Map<String, dynamic> studentData,
}) async {
  final pin = normalizeStudentPin(studentData['rollNumber']?.toString() ?? '');
  if (pin.isEmpty) throw const DuplicateStudentPinException('Enter a roll number.');

  final existingStudents = await firestore.collection('students').get();
  if (existingStudents.docs.any((doc) =>
      normalizeStudentPin(doc.data()['rollNumber']?.toString() ?? '') == pin)) {
    throw const DuplicateStudentPinException(
      'That roll number is already assigned to another student.',
    );
  }

  final studentRef = firestore.collection('students').doc(studentId);
  final reservationRef = firestore
      .collection('studentPinReservations')
      .doc(_pinReservationId(pin));

  await firestore.runTransaction((transaction) async {
    final reservation = await transaction.get(reservationRef);
    if (reservation.exists) {
      throw const DuplicateStudentPinException(
        'That roll number is already assigned to another student.',
      );
    }
    transaction.set(studentRef, {
      ...studentData,
      'rollNumber': studentData['rollNumber'].toString().trim(),
      'rollNumberNormalized': pin,
    });
    transaction.set(reservationRef, {
      'studentId': studentId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  });
}

/// Moves a student's reservation atomically when their roll number is edited.
Future<void> updateStudentWithUniquePin({
  required FirebaseFirestore firestore,
  required String studentId,
  required String previousPin,
  required String newPin,
  required Map<String, dynamic> studentData,
}) async {
  final normalizedNewPin = normalizeStudentPin(newPin);
  final normalizedPreviousPin = normalizeStudentPin(previousPin);
  if (normalizedNewPin.isEmpty) {
    throw const DuplicateStudentPinException('Enter a roll number.');
  }

  final existingStudents = await firestore.collection('students').get();
  if (existingStudents.docs.any((doc) =>
      doc.id != studentId &&
      normalizeStudentPin(doc.data()['rollNumber']?.toString() ?? '') ==
          normalizedNewPin)) {
    throw const DuplicateStudentPinException(
      'That roll number is already assigned to another student.',
    );
  }

  final studentRef = firestore.collection('students').doc(studentId);
  final newReservationRef = firestore
      .collection('studentPinReservations')
      .doc(_pinReservationId(normalizedNewPin));
  final oldReservationRef = normalizedPreviousPin.isEmpty
      ? null
      : firestore
            .collection('studentPinReservations')
            .doc(_pinReservationId(normalizedPreviousPin));

  await firestore.runTransaction((transaction) async {
    final newReservation = await transaction.get(newReservationRef);
    final oldReservation = normalizedPreviousPin.isEmpty ||
            normalizedPreviousPin == normalizedNewPin
        ? null
        : await transaction.get(oldReservationRef!);
    if (newReservation.exists &&
        newReservation.data()?['studentId'] != studentId) {
      throw const DuplicateStudentPinException(
        'That roll number is already assigned to another student.',
      );
    }

    transaction.update(studentRef, {
      ...studentData,
      'rollNumber': newPin.trim(),
      'rollNumberNormalized': normalizedNewPin,
    });
    transaction.set(newReservationRef, {'studentId': studentId});
    if (normalizedPreviousPin.isNotEmpty &&
        normalizedPreviousPin != normalizedNewPin) {
      if (oldReservation?.data()?['studentId'] == studentId) {
        transaction.delete(oldReservationRef!);
      }
    }
  });
}

/// Deletes a student and releases their PIN claim in the same transaction.
Future<void> deleteStudentAndReleasePin({
  required FirebaseFirestore firestore,
  required String studentId,
}) async {
  final studentRef = firestore.collection('students').doc(studentId);

  await firestore.runTransaction((transaction) async {
    final student = await transaction.get(studentRef);
    if (!student.exists) return;

    final pin = normalizeStudentPin(
      student.data()?['rollNumber']?.toString() ?? '',
    );
    final reservationRef = pin.isEmpty
        ? null
        : firestore
              .collection('studentPinReservations')
              .doc(_pinReservationId(pin));
    final reservation = reservationRef == null
        ? null
        : await transaction.get(reservationRef);

    transaction.delete(studentRef);
    if (reservation?.data()?['studentId'] == studentId) {
      transaction.delete(reservationRef!);
    }
  });
}

class DuplicateStudentPinException implements Exception {
  const DuplicateStudentPinException(this.message);

  final String message;

  @override
  String toString() => message;
}
