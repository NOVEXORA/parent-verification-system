// lib/gate_keeper_verify_page.dart
//
// Workflow (Slide 6): PIN -> find student -> capture visitor photo -> OTP
// fallback -> verified / flagged -> logged to Firestore `requests`.

import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'camera_capture_page.dart';
import 'services/face_match_decision.dart';
import 'services/otp_service.dart';
import 'services/face_recognition_service_web.dart'
    if (dart.library.io) 'services/face_recognition_service.dart'
    as face_recognition;

const _blue = Color(0xFF1D2B64);

enum _VerifyStep {
  enterPin,
  studentFound,
  scanning,
  result,
  otpEntry,
  otpSuccess,
}

class GatekeeperVerifyPage extends StatefulWidget {
  const GatekeeperVerifyPage({super.key});

  @override
  State<GatekeeperVerifyPage> createState() => _GatekeeperVerifyPageState();
}

class _GatekeeperVerifyPageState extends State<GatekeeperVerifyPage> {
  final _pinController = TextEditingController();
  final _otpCodeController = TextEditingController();

  _VerifyStep _step = _VerifyStep.enterPin;
  bool _isBusy = false;
  String? _error;
  Uint8List? _visitorPhoto;

  Map<String, dynamic>? _studentData;
  Map<String, dynamic>? _selectedVisitorData;
  String? _studentId;
  String? _otpRequestId;

  String _resultStatus = '';
  String _resultVisitorName = '';
  String _resultRelationship = '';
  double _resultScore = 0;

  @override
  void dispose() {
    _pinController.dispose();
    _otpCodeController.dispose();
    super.dispose();
  }

  // ============================================================
  // STEP 1: FIND STUDENT BY PIN (rollNumber)
  // ============================================================

  Future<void> _findStudent() async {
    final pin = _pinController.text.trim();
    if (pin.isEmpty) {
      setState(() => _error = 'Enter the student roll number.');
      return;
    }

    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      final query = await FirebaseFirestore.instance
          .collection('students')
          .where('rollNumber', isEqualTo: pin)
          .limit(2)
          .get();

      if (query.docs.isEmpty) {
        setState(() {
          _error = 'No student found for roll number "$pin".';
          _isBusy = false;
        });
        return;
      }

      if (query.docs.length > 1) {
        setState(() {
          _error =
              'More than one student has this roll number. Ask an administrator to resolve the duplicate.';
          _isBusy = false;
        });
        return;
      }

      setState(() {
        _studentData = query.docs.first.data();
        _studentId = query.docs.first.id;
        _step = _VerifyStep.studentFound;
        _isBusy = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Lookup failed: $e';
        _isBusy = false;
      });
    }
  }

  Future<void> _scanVisitor() async {
    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      final photo = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(builder: (_) => const CameraCapturePage()),
      );

      if (!mounted) return;
      if (photo == null) return;

      setState(() {
        _visitorPhoto = photo;
        _step = _VerifyStep.scanning;
      });

      final visitorEmbeddings = await face_recognition
          .FaceRecognitionService
          .instance
          .getEmbeddingCandidatesFromBytes(photo);
      final visitors = await FirebaseFirestore.instance
          .collection('students')
          .doc(_studentId!)
          .collection('approvedVisitors')
          .get();
      final recognition = face_recognition.FaceRecognitionService.instance;

      String? bestName;
      String? bestRelationship;
      QueryDocumentSnapshot<Map<String, dynamic>>? bestVisitor;
      var bestScore = -1.0;
      var registeredPhotoCount = 0;

      for (final visitor in visitors.docs) {
        final visitorData = visitor.data();
        List<List<double>> registeredEmbeddings = [];
        final storedEmbedding = visitorData['faceEmbedding'];
        if (storedEmbedding is Map) {
          registeredEmbeddings = storedEmbedding.values
              .whereType<List>()
              .map(
                (vector) => vector
                    .whereType<num>()
                    .map((value) => value.toDouble())
                    .toList(),
              )
              .where((vector) => vector.isNotEmpty)
              .toList();
        } else if (storedEmbedding is List && storedEmbedding.isNotEmpty) {
          if (storedEmbedding.first is List) {
            registeredEmbeddings = storedEmbedding
                .whereType<List>()
                .map(
                  (vector) =>
                      vector.whereType<num>().map((v) => v.toDouble()).toList(),
                )
                .where((vector) => vector.isNotEmpty)
                .toList();
          } else if (storedEmbedding.every((value) => value is num)) {
            registeredEmbeddings = [
              storedEmbedding
                  .whereType<num>()
                  .map((v) => v.toDouble())
                  .toList(),
            ];
          }
        }
        if (registeredEmbeddings.isEmpty) {
          final photoBase64 = visitorData['photoBase64']?.toString();
          if (photoBase64 == null || photoBase64.isEmpty) continue;
          registeredEmbeddings = await recognition
              .getEmbeddingCandidatesFromBytes(base64Decode(photoBase64));
        }
        registeredPhotoCount++;
        var score = -1.0;
        for (final visitorEmbedding in visitorEmbeddings) {
          for (final registeredEmbedding in registeredEmbeddings) {
            final candidateScore = recognition.compare(
              visitorEmbedding,
              registeredEmbedding,
            );
            if (candidateScore > score) score = candidateScore;
          }
        }
        if (score > bestScore) {
          bestScore = score;
          bestName = visitorData['name']?.toString();
          bestRelationship = visitorData['relationship']?.toString();
          bestVisitor = visitor;
        }
      }

      if (!mounted) return;
      final resultStatus = registeredPhotoCount == 0
          ? 'no_registered_faces'
          : isConfidentFaceMatch(bestScore: bestScore)
          ? 'matched'
          : 'rejected';
      final matched = resultStatus == 'matched';
      final primaryVisitors = visitors.docs
          .where((doc) => doc.data()['primaryContact'] == true)
          .toList();
      final selectedVisitorDoc =
          bestVisitor ??
          (primaryVisitors.isNotEmpty ? primaryVisitors.first : null);
      final selectedVisitor = selectedVisitorDoc?.data();
      _selectedVisitorData = selectedVisitor == null
          ? null
          : {...selectedVisitor, '_visitorId': selectedVisitorDoc!.id};

      await _logRequest(
        status: matched ? 'face_verified' : 'rejected',
        method: 'face',
        visitorName: matched
            ? bestName ?? 'Registered Contact'
            : 'Unmatched Visitor',
        relationship: matched ? bestRelationship : null,
        visitorEmail: matched ? bestVisitor!.data()['email']?.toString() : null,
        matchScore: bestScore < 0 ? 0 : bestScore,
      );

      if (!mounted) return;
      setState(() {
        _resultStatus = resultStatus;
        _resultVisitorName = matched
            ? bestName ?? 'Registered Contact'
            : 'Unmatched Visitor';
        _resultRelationship = bestRelationship ?? 'Parent / Relative';
        _resultScore = bestScore;
        _error = null;
        _step = matched ? _VerifyStep.result : _VerifyStep.otpEntry;
      });
      if (!matched) {
        await _sendOtp(primaryParentOnly: true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Face comparison failed: $error. Use OTP instead.';
          _step = _VerifyStep.studentFound;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }
  // ============================================================
  // OTP FLOW
  // ============================================================

  Future<void> _sendOtp({bool primaryParentOnly = false}) async {
    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      var relative = primaryParentOnly ? null : _selectedVisitorData;
      if (relative == null || primaryParentOnly) {
        final primaryVisitors = await FirebaseFirestore.instance
            .collection('students')
            .doc(_studentId!)
            .collection('approvedVisitors')
            .where('primaryContact', isEqualTo: true)
            .limit(1)
            .get();
        if (primaryVisitors.docs.isNotEmpty) {
          final primary = primaryVisitors.docs.first;
          relative = {...primary.data(), '_visitorId': primary.id};
        }
      }

      final visitorId = relative?['_visitorId']?.toString();
      var email = relative?['email']?.toString().trim().toLowerCase() ?? '';
      final registrations = await FirebaseFirestore.instance
          .collection('parentEmails')
          .where('studentId', isEqualTo: _studentId)
          .get();
      final normalizedStudentEmail =
          _studentData?['parentEmailNormalized']
              ?.toString()
              .trim()
              .toLowerCase() ??
          _studentData?['parentEmail']?.toString().trim().toLowerCase() ??
          '';
      QueryDocumentSnapshot<Map<String, dynamic>>? registeredEmail;
      for (final registration in registrations.docs) {
        final data = registration.data();
        final matchesVisitor =
            visitorId == null || data['visitorId']?.toString() == visitorId;
        final registeredAddress =
            data['emailNormalized']?.toString().trim().toLowerCase() ?? '';
        if (matchesVisitor &&
            (email.isEmpty
                ? (visitorId != null ||
                      registeredAddress == normalizedStudentEmail)
                : registeredAddress == email)) {
          registeredEmail = registration;
          break;
        }
      }
      email = email.isNotEmpty
          ? email
          : registeredEmail
                    ?.data()['emailNormalized']
                    ?.toString()
                    .trim()
                    .toLowerCase() ??
                normalizedStudentEmail;
      if (email.isEmpty || registeredEmail == null) {
        throw StateError(
          'No registered email is linked to this student\'s primary parent. Ask the warden to add it.',
        );
      }
      _selectedVisitorData = {
        ...?relative,
        'email': email,
        'name': relative?['name'] ?? registeredEmail.data()['visitorName'],
        'relationship':
            relative?['relationship'] ?? registeredEmail.data()['relationship'],
      };

      final ref = await OtpService.sendOtpRequest(
        studentId: _studentId!,
        studentName: _studentData?['studentName']?.toString() ?? '--',
        parentPhone:
            _selectedVisitorData?['phoneE164']?.toString() ??
            _selectedVisitorData?['phone']?.toString() ??
            '',
        parentEmail: email,
        visitorName: _selectedVisitorData?['name']?.toString(),
        relationship: _selectedVisitorData?['relationship']?.toString(),
      );
      setState(() {
        _otpRequestId = ref.id;
        _otpCodeController.clear();
        _step = _VerifyStep.otpEntry;
        _isBusy = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Could not create OTP request: $e';
        _isBusy = false;
      });
    }
  }

  Future<void> _verifyOtpCode() async {
    final code = _otpCodeController.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from the parent.');
      return;
    }

    setState(() {
      _isBusy = true;
      _error = null;
    });

    final ok = await OtpService.verifyOtp(
      otpRequestId: _otpRequestId!,
      enteredCode: code,
    );

    if (ok) {
      await _logRequest(
        status: 'otp_verified',
        method: 'otp',
        visitorName:
            _selectedVisitorData?['name']?.toString() ?? 'OTP Verified Visitor',
        relationship: _selectedVisitorData?['relationship']?.toString(),
        visitorEmail: _selectedVisitorData?['email']?.toString(),
      );
      setState(() {
        _isBusy = false;
        _step = _VerifyStep.otpSuccess;
      });
    } else {
      await _logRequest(
        status: 'rejected',
        method: 'otp',
        visitorName:
            _selectedVisitorData?['name']?.toString() ?? 'Unverified Visitor',
        relationship: _selectedVisitorData?['relationship']?.toString(),
        visitorEmail: _selectedVisitorData?['email']?.toString(),
      );
      setState(() {
        _isBusy = false;
        _error =
            'Incorrect or expired code. Ask the parent to check the portal again.';
      });
    }
  }

  Future<void> _cancelOtp() async {
    final requestId = _otpRequestId;
    if (requestId == null) {
      setState(() => _step = _VerifyStep.studentFound);
      return;
    }
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await OtpService.cancelOtp(requestId);
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _otpRequestId = null;
        _step = _VerifyStep.studentFound;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error = 'Could not cancel the code request: $error';
      });
    }
  }

  Future<void> _logRequest({
    required String status,
    required String visitorName,
    required String method,
    String? relationship,
    String? visitorEmail,
    double matchScore = 0,
  }) {
    return FirebaseFirestore.instance.collection('requests').add({
      'studentId': _studentId,
      'studentName': _studentData?['studentName']?.toString() ?? '--',
      'studentPin': _studentData?['rollNumber']?.toString() ?? '--',
      'visitorName': visitorName,
      'relationship': relationship,
      'status': status,
      'method': method,
      'visitorEmail': visitorEmail,
      'matchScore': matchScore,
      'gatekeeperUid': FirebaseAuth.instance.currentUser?.uid,
      'gatekeeperEmail': FirebaseAuth.instance.currentUser?.email,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _reset() {
    setState(() {
      _pinController.clear();
      _otpCodeController.clear();
      _studentData = null;
      _studentId = null;
      _selectedVisitorData = null;
      _otpRequestId = null;
      _visitorPhoto = null;
      _error = null;
      _resultStatus = '';
      _resultVisitorName = '';
      _resultRelationship = '';
      _resultScore = 0;
      _step = _VerifyStep.enterPin;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: const Text('Verify Visitor'),
        centerTitle: true,
        backgroundColor: _blue,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: _buildStep(),
          ),
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case _VerifyStep.enterPin:
        return _enterPinCard();
      case _VerifyStep.studentFound:
        return _studentFoundCard();
      case _VerifyStep.scanning:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Column(
            children: [
              CircularProgressIndicator(color: _blue),
              SizedBox(height: 16),
              Text('Comparing face...'),
            ],
          ),
        );
      case _VerifyStep.result:
        return _resultCard();
      case _VerifyStep.otpEntry:
        return _otpEntryCard();
      case _VerifyStep.otpSuccess:
        return _otpSuccessCard();
    }
  }

  Widget _card({required Widget child}) => Card(
    elevation: 3,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: Padding(padding: const EdgeInsets.all(24), child: child),
  );

  Widget _enterPinCard() {
    return _card(
      child: Column(
        children: [
          const Icon(Icons.badge_outlined, size: 60, color: _blue),
          const SizedBox(height: 14),
          const Text(
            'Enter Student Roll Number',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _pinController,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Student Roll Number',
              prefixIcon: Icon(Icons.pin_outlined),
            ),
            onSubmitted: (_) => _findStudent(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isBusy ? null : _findStudent,
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
              ),
              child: _isBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('FIND STUDENT'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _studentFoundCard() {
    final data = _studentData!;
    return _card(
      child: Column(
        children: [
          const CircleAvatar(
            radius: 34,
            backgroundColor: _blue,
            child: Icon(Icons.person, color: Colors.white, size: 34),
          ),
          const SizedBox(height: 14),
          Text(
            data['studentName']?.toString() ?? '--',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '${data['department'] ?? '--'} • ${data['year'] ?? '--'}',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 4),
          Text(
            'Roll Number: ${data['rollNumber'] ?? '--'}',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isBusy ? null : _scanVisitor,
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('SCAN VISITOR FACE'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          if (_visitorPhoto != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                _visitorPhoto!,
                width: 120,
                height: 120,
                fit: BoxFit.cover,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isBusy
                  ? null
                  : () => _sendOtp(primaryParentOnly: true),
              icon: const Icon(Icons.key_outlined),
              label: const Text('SHOW CODE IN PARENT PORTAL'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
              ),
            ),
          ),

          TextButton(
            onPressed: _reset,
            child: const Text('Cancel / Different Student'),
          ),
        ],
      ),
    );
  }

  Widget _otpEntryCard() {
    return _card(
      child: Column(
        children: [
          const Icon(Icons.vpn_key_outlined, size: 60, color: Colors.orange),
          const SizedBox(height: 14),
          const Text(
            'Enter Code From Parent Portal',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'The 6-digit code is available in the Parent Portal for ${_studentData?['studentName'] ?? 'this student'}.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _otpCodeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              letterSpacing: 8,
              fontWeight: FontWeight.bold,
            ),
            decoration: const InputDecoration(counterText: ''),
            onSubmitted: (_) => _verifyOtpCode(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isBusy ? null : _verifyOtpCode,
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
              ),
              child: _isBusy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('VERIFY CODE'),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _isBusy ? null : _cancelOtp,
            child: const Text('Cancel OTP'),
          ),
        ],
      ),
    );
  }

  Widget _otpSuccessCard() {
    return _card(
      child: Column(
        children: [
          const Icon(Icons.verified_rounded, size: 70, color: Colors.green),
          const SizedBox(height: 14),
          const Text(
            'Entry Verified (OTP)',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Parent confirmed this visit for ${_studentData?['studentName'] ?? '--'}.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _reset,
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('DONE — NEXT VISITOR'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard() {
    late final Color color;
    late final IconData icon;
    late final String title;
    late final String subtitle;

    switch (_resultStatus) {
      case 'matched':
        color = Colors.green;
        icon = Icons.verified_rounded;
        title = 'Registered Face Similarity Match';
        subtitle =
            'The visitor matched registered contact $_resultVisitorName ($_resultRelationship) with ${(_resultScore * 100).toStringAsFixed(0)}% face similarity.';
        break;
      case 'rejected':
        color = Colors.orange;
        icon = Icons.warning_amber_rounded;
        title = 'No Confident Face Match';
        subtitle =
            'No registered face matched confidently. Do not treat this scan as verification; use OTP to confirm the visit.';
        break;
      case 'no_registered_faces':
        color = Colors.orange;
        icon = Icons.face_retouching_off;
        title = 'No Registered Parent Photos';
        subtitle =
            'There are no saved parent or relative photos for this student. Use OTP to confirm the visit.';
        break;
      default:
        color = Colors.red;
        icon = Icons.person_off_rounded;
        title = 'Face Check Unavailable';
        subtitle = 'Use OTP to confirm this visit.';
    }

    return _card(
      child: Column(
        children: [
          Icon(icon, size: 70, color: color),
          const SizedBox(height: 14),
          Text(
            title,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
          const SizedBox(height: 24),
          if (_resultStatus != 'matched') ...[
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isBusy ? null : _sendOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade800,
                  foregroundColor: Colors.white,
                ),
                child: const Text('SHOW CODE IN PARENT PORTAL'),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton(
              onPressed: () => setState(() => _step = _VerifyStep.studentFound),
              child: const Text('BACK'),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _reset,
            child: const Text('Done — Next Visitor'),
          ),
        ],
      ),
    );
  }
}
