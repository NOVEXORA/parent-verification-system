import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'parent_relative_page.dart';
import 'services/student_catalog.dart';

class StudentRegistrationPage extends StatefulWidget {
  const StudentRegistrationPage({super.key});

  @override
  State<StudentRegistrationPage> createState() =>
      _StudentRegistrationPageState();
}

class _StudentRegistrationPageState extends State<StudentRegistrationPage> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final rollNumberController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();

  String? selectedDepartment;
  String? selectedYear;

  bool isLoading = false;

  final List<String> departments = allowedStudentBranches;
  final List<String> years = ['1st Year', '2nd Year', '3rd Year'];

  Future<void> registerStudent() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final studentRef = FirebaseFirestore.instance
          .collection('students')
          .doc();

      await createStudentWithUniquePin(
        firestore: FirebaseFirestore.instance,
        studentId: studentRef.id,
        studentData: {
        'studentName': nameController.text.trim(),
        'rollNumber': rollNumberController.text.trim(),
        'email': emailController.text.trim(),
        'phone': phoneController.text.trim(),
        'department': selectedDepartment,
        'year': selectedYear,
        'createdAt': FieldValue.serverTimestamp(),
        },
      );

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      _showSuccessDialog(studentRef.id);
    } on DuplicateStudentPinException catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Registration failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showSuccessDialog(String studentId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Registration Complete',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: const Text(
            'Student has been registered successfully. Would you like to add a parent or relative now?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Later'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                if (!mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ParentRelativePage(studentId: studentId),
                  ),
                );
              },
              child: const Text('Add Parent'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    rollNumberController.dispose();
    emailController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),

      appBar: AppBar(
        title: Text(
          'Student Registration',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF1D2B64),
        foregroundColor: Colors.white,
        elevation: 0,
      ),

      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),

          child: Column(
            children: [
              _sectionTitle(Icons.school_outlined, 'Student Information'),

              const SizedBox(height: 15),

              _buildField(
                controller: nameController,
                label: 'Student Name',
                icon: Icons.person_outline,
              ),

              const SizedBox(height: 14),

              _buildField(
                controller: rollNumberController,
                label: 'Roll Number',
                icon: Icons.badge_outlined,
              ),

              const SizedBox(height: 14),

              _buildField(
                controller: emailController,
                label: 'Email',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),

              const SizedBox(height: 14),

              _buildField(
                controller: phoneController,
                label: 'Phone',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 14),

              DropdownButtonFormField<String>(
                initialValue: selectedDepartment,

                decoration: InputDecoration(
                  labelText: 'Branch',
                  prefixIcon: const Icon(Icons.account_balance_outlined),
                ),
                isExpanded: true,
                items: departments.map((department) {
                  return DropdownMenuItem<String>(
                    value: department,
                    child: Text(
                      department,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  );
                }).toList(),
                selectedItemBuilder: (context) => departments
                    .map(
                      (department) => Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          department,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    )
                    .toList(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select branch';
                  }
                  return null;
                },

                onChanged: (value) {
                  setState(() {
                    selectedDepartment = value;
                  });
                },
              ),

              const SizedBox(height: 14),

              DropdownButtonFormField<String>(
                initialValue: selectedYear,

                decoration: InputDecoration(
                  labelText: 'Year',
                  prefixIcon: const Icon(Icons.calendar_today_outlined),
                ),

                items: years.map((year) {
                  return DropdownMenuItem<String>(
                    value: year,
                    child: Text(year),
                  );
                }).toList(),

                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select year';
                  }
                  return null;
                },

                onChanged: (value) {
                  setState(() {
                    selectedYear = value;
                  });
                },
              ),

              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 54,

                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : registerStudent,

                  icon: isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.person_add_alt_1),

                  label: Text(
                    isLoading ? 'Registering...' : 'Register Student',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),

                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D2B64),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF1D2B64)),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return '$label is required';
        }
        return null;
      },
    );
  }
}
