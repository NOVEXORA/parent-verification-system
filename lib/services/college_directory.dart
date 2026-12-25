class College {
  const College({required this.name, required this.code});

  final String name;
  final String code;
}

/// The college this deployment currently serves.
const String activeCollegeName =
    'Dr. BR Ambedkar Government Model Residential Polytechnic for Women (SC)';
const String activeCollegeCode = '087';
const String bootstrapPrincipalEmail = 'priyagone24@gmail.com';

const College activeCollege = College(
  name: activeCollegeName,
  code: activeCollegeCode,
);
