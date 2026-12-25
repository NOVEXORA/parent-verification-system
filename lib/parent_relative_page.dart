import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'camera_capture_page.dart';
import 'services/phone_number.dart';
import 'services/face_recognition_service_web.dart'
    if (dart.library.io) 'services/face_recognition_service.dart'
    as face_recognition;

class ParentRelativePage extends StatefulWidget {
  final String studentId;

  const ParentRelativePage({super.key, required this.studentId});

  @override
  State<ParentRelativePage> createState() => _ParentRelativePageState();
}

class _ParentRelativePageState extends State<ParentRelativePage> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  String? selectedRelationship;

  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final addressController = TextEditingController();

  Uint8List? relativePhoto;

  // FACE RECOGNITION VARIABLES NI TISEYESAM
  // List<double>? relativeEmbedding;
  // bool isDetectingFace = false;
  // String? faceError;

  bool primaryContact = false;
  bool otpVerification = true;
  bool isLoading = false;

  final List<Map<String, dynamic>> relationships = [
    {'name': 'Mother', 'label': 'Mother', 'icon': Icons.woman},
    {'name': 'Father', 'label': 'Father', 'icon': Icons.man},
    {'name': 'Guardian', 'label': 'Guardian', 'icon': Icons.supervisor_account},
    {'name': 'Brother', 'label': 'Brother', 'icon': Icons.person},
    {'name': 'Sister', 'label': 'Sister', 'icon': Icons.person_outline},
  ];

  String _relationshipLabel(String? name) {
    if (name == null) return '';
    final match = relationships.firstWhere(
      (r) => r['name'] == name,
      orElse: () => {'label': name},
    );
    return match['label'] as String;
  }

  void selectRelationship(String relationship) {
    setState(() {
      selectedRelationship = relationship;

      nameController.clear();
      phoneController.clear();
      emailController.clear();
      addressController.clear();

      relativePhoto = null;
      // relativeEmbedding = null;
      // faceError = null;

      primaryContact = false;
      otpVerification = true;
    });
  }

  Future<void> capturePhoto() async {
    final photo = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(builder: (_) => const CameraCapturePage()),
    );

    if (photo == null || !mounted) return;

    setState(() {
      relativePhoto = photo;
    });
  }

  Future<String> _encodePhotoAsBase64(Uint8List bytes) async {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw Exception('Could not read the captured photo.');
    }
    // Resize for safe Firestore storage (<1MB)
    final resized = img.copyResize(decoded, width: 600);
    final jpg = img.encodeJpg(resized, quality: 70);
    return base64Encode(jpg);
  }

  Future<void> saveRelative() async {
    if (selectedRelationship == null) {
      showMessage('Please select a relationship.', Colors.red);
      return;
    }

    if (nameController.text.trim().isEmpty) {
      showMessage('Please enter the name.', Colors.red);
      return;
    }

    if (phoneController.text.trim().isEmpty) {
      showMessage('Please enter the mobile number.', Colors.red);
      return;
    }
    late final String parentPhoneE164;
    try {
      parentPhoneE164 = normalizePhoneNumber(phoneController.text);
    } on FormatException catch (error) {
      showMessage(error.message.toString(), Colors.red);
      return;
    }

    final parentEmail = emailController.text.trim().toLowerCase();
    if (parentEmail.isEmpty) {
      showMessage('Enter this relative\'s email address.', Colors.red);
      return;
    }
    if (parentEmail.isNotEmpty &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(parentEmail)) {
      showMessage('Enter a valid email address.', Colors.red);
      return;
    }

    if (relativePhoto == null) {
      showMessage('Please upload/capture a photo.', Colors.red);
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final String photoBase64 = await _encodePhotoAsBase64(relativePhoto!);
      final embeddings = await face_recognition.FaceRecognitionService.instance
          .getEmbeddingCandidatesFromBytes(relativePhoto!);
      final embeddingMap = <String, List<double>>{
        for (var i = 0; i < embeddings.length; i++)
          'candidate$i': embeddings[i],
      };
      final studentSnapshot = await firestore
          .collection('students')
          .doc(widget.studentId)
          .get();

      final visitorsRef = firestore
          .collection('students')
          .doc(widget.studentId)
          .collection('approvedVisitors');

      final newVisitorRef = visitorsRef.doc();
      final emailKey = base64Url
          .encode(utf8.encode(parentEmail))
          .replaceAll('=', '');
      final parentEmailRef = firestore
          .collection('parentEmails')
          .doc('${emailKey}_${widget.studentId}_${newVisitorRef.id}');
      final lookupId = sha256.convert(utf8.encode(parentEmail)).toString();
      final parentEmailLookupRef = firestore
          .collection('parentEmailLookup')
          .doc(lookupId);
      final batch = firestore.batch();

      if (primaryContact) {
        final existingPrimaries = await visitorsRef
            .where('primaryContact', isEqualTo: true)
            .get();

        for (final doc in existingPrimaries.docs) {
          batch.update(doc.reference, {'primaryContact': false});
        }
      }

      batch.set(newVisitorRef, {
        'name': nameController.text.trim(),
        'relationship': selectedRelationship,
        'phone': phoneController.text.trim(),
        'phoneE164': parentPhoneE164,
        'email': parentEmail,
        'address': addressController.text.trim(),
        'photoBase64': photoBase64,
        'primaryContact': primaryContact,
        'otpEnabled': otpVerification,

        // STATUS UPDATED FOR REGISTRATION FLOW
        'verificationStatus': 'registered',
        'emailVerified': true,
        'faceVerificationStatus': 'registered',
        'faceEmbedding': embeddingMap,

        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.set(parentEmailRef, {
        'emailNormalized': parentEmail,
        'studentId': widget.studentId,
        'studentName':
            studentSnapshot.data()?['studentName']?.toString() ?? '--',
        'visitorId': newVisitorRef.id,
        'visitorName': nameController.text.trim(),
        'relationship': selectedRelationship,
        'verified': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(parentEmailLookupRef, {'registered': true});

      if (primaryContact) {
        batch.update(firestore.collection('students').doc(widget.studentId), {
          'parentPhone': phoneController.text.trim(),
          'parentPhoneE164': parentPhoneE164,
          'parentEmail': parentEmail,
          'parentEmailNormalized': parentEmail,
        });
      }
      await batch.commit();

      if (!mounted) return;

      final relLabel = _relationshipLabel(selectedRelationship);

      showMessage(
        '$relLabel saved. Email registration is complete.',
        Colors.green,
      );

      // RESET FORM
      setState(() {
        selectedRelationship = null;
        nameController.clear();
        phoneController.clear();
        emailController.clear();
        addressController.clear();
        relativePhoto = null;
        primaryContact = false;
        otpVerification = true;
      });
    } on FirebaseException catch (error) {
      final message = error.code == 'permission-denied'
          ? 'Firestore denied registration. Deploy the latest Firestore rules with `firebase deploy --only firestore:rules`, then sign in again as an approved Warden.'
          : 'Unable to save details: ${error.message ?? error.code}';
      showMessage(message, Colors.red);
    } catch (e) {
      showMessage('Unable to save details: $e', Colors.red);
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void showMessage(String message, Color color) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Widget relationshipButton(Map<String, dynamic> relation) {
    final bool selected = selectedRelationship == relation['name'];

    return GestureDetector(
      onTap: () {
        selectRelationship(relation['name']);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 105,
        height: 105,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1D2B64) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? const Color(0xFF1D2B64) : Colors.grey.shade300,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.20),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              relation['icon'],
              size: 35,
              color: selected ? Colors.white : const Color(0xFF1D2B64),
            ),
            const SizedBox(height: 8),
            Text(
              relation['label'] as String,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : const Color(0xFF263238),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget photoUploadBox() {
    return GestureDetector(
      // Removed isDetectingFace check since it's always false now
      onTap: capturePhoto,
      child: Container(
        width: 170,
        height: 170,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade300, width: 1.5),
        ),
        child: relativePhoto == null
            ? const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_a_photo_outlined,
                    size: 48,
                    color: Color(0xFF1D2B64),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Open Camera',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Take a live photo',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              )
            : ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.memory(
                  relativePhoto!,
                  width: 170,
                  height: 170,
                  fit: BoxFit.cover,
                ),
              ),
      ),
    );
  }

  // FACE STATUS BADGE NI TISEYESAM (Not needed for registration)
  // Widget faceStatusBadge() { ... }

  Widget buildRelativeForm() {
    if (selectedRelationship == null) {
      return const SizedBox();
    }

    final relLabel = _relationshipLabel(selectedRelationship);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(top: 25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_add_alt_1, color: Color(0xFF1D2B64)),
                const SizedBox(width: 10),
                Text(
                  '$relLabel Details',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),

            const SizedBox(height: 14),

            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile Number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),

            const SizedBox(height: 14),

            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: primaryContact
                    ? 'Parent Email (required for portal access)'
                    : 'Email Address',
                prefixIcon: const Icon(Icons.email_outlined),
              ),
            ),

            const SizedBox(height: 14),

            TextField(
              controller: addressController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Address',
                prefixIcon: Icon(Icons.home_outlined),
              ),
            ),

            const SizedBox(height: 22),

            const Center(
              child: Text(
                'Face Photo',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),

            const SizedBox(height: 12),

            Center(child: photoUploadBox()),

            // REMOVED faceStatusBadge() call
            const SizedBox(height: 10),
            const Center(
              child: Text(
                'Photo will be used for gate verification later.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ),

            const SizedBox(height: 20),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Primary Contact',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Use this person for verification and Parent Portal email sign-in',
              ),
              value: primaryContact,
              onChanged: (value) {
                setState(() {
                  primaryContact = value;
                });
              },
            ),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'OTP Verification',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text('Send OTP if face recognition fails'),
              value: otpVerification,
              onChanged: (value) {
                setState(() {
                  otpVerification = value;
                });
              },
            ),

            const SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                // Removed isDetectingFace check
                onPressed: isLoading ? null : saveRelative,
                icon: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(isLoading ? 'SAVING...' : 'SAVE $relLabel'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00897B),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 253, 254, 255),
      appBar: AppBar(
        title: const Text('Parent / Relative Registration'),
        centerTitle: true,
        backgroundColor: const Color.fromARGB(0, 188, 193, 224),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 75,
                          height: 75,
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF1D2B64,
                            ).withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.family_restroom,
                            size: 42,
                            color: Color(0xFF1D2B64),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Register Parent / Relative',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF16324F),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Add their details and photo. Face verification happens at the gate.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  const Text(
                    'Select Relationship',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 15),

                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: relationships
                        .map((relation) => relationshipButton(relation))
                        .toList(),
                  ),

                  buildRelativeForm(),

                  const SizedBox(height: 30),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: Color(0xFF1D2B64),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'This photo is stored securely. It will be used ONLY when they visit the college gate for verification.',
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    emailController.dispose();
    addressController.dispose();
    super.dispose();
  }
}
