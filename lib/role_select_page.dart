import 'package:flutter/material.dart';

import 'login_page.dart';
import 'parent_login_page.dart';
import 'registration_page.dart';

const _navy = Color(0xFF1D2B64);
const _pageBlue = Color(0xFFEEF3FC);
const _tileBlue = Color(0xFFDCE7FA);
const _orange = Color(0xFFFF9800);

/// Lets users choose which account type to log in with or create.
class RoleSelectPage extends StatelessWidget {
  final bool isSignup;

  const RoleSelectPage({super.key, required this.isSignup});

  void _openRole(BuildContext context, String role) {
    final page = isSignup
        ? RegistrationPage(role: role)
        : role == 'Parent'
            ? const ParentLoginPage()
            : LoginPage(role: role);
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final roles = isSignup
        ? const [
            _Role('Principal', 'Create principal account', Icons.workspace_premium_outlined),
            _Role('Warden', 'Needs Principal approval', Icons.key_outlined),
            _Role('Gatekeeper', 'Needs Principal approval', Icons.login_rounded),
          ]
        : const [
            _Role('Principal', 'Manage staff & approvals', Icons.workspace_premium_outlined),
            _Role('Warden', 'Students & parents', Icons.key_outlined),
            _Role('Gatekeeper', 'Gate verification', Icons.login_rounded),
            _Role('Parent', 'Sign in with registered email', Icons.favorite_border_rounded),
          ];

    return Scaffold(
      backgroundColor: _pageBlue,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(context).top + 8, 20, 24),
              decoration: const BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    tooltip: 'Back',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Select Your Role',
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(isSignup ? 'Create account as' : 'Login as',
                      style: const TextStyle(color: Colors.white, fontSize: 14)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
                children: [
                  for (final role in roles) ...[
                    _RoleTile(
                      role: role,
                      onTap: () => _openRole(context, role.name),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (isSignup)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Parents sign in through the Parent Portal using an email link.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF526A9F), fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Role {
  final String name;
  final String subtitle;
  final IconData icon;

  const _Role(this.name, this.subtitle, this.icon);
}

class _RoleTile extends StatelessWidget {
  final _Role role;
  final VoidCallback onTap;

  const _RoleTile({required this.role, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _tileBlue,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFB7CDF5)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: _orange,
                child: Icon(role.icon, color: Colors.white, size: 23),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(role.name,
                        style: const TextStyle(color: _navy, fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(role.subtitle,
                        style: const TextStyle(color: Color(0xFF526A9F), fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: _navy),
            ],
          ),
        ),
      ),
    );
  }
}
