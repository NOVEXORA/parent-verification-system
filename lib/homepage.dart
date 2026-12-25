import 'package:flutter/material.dart';

import 'role_select_page.dart';
import 'services/college_directory.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const Color _navy = Color(0xFF1D2B64);
  static const Color _burntOrange = Color(0xFFE8700A);
  static const Color _paleTop = Color(0xFFF7F9FE);
  static const Color _paleBottom = Color(0xFFDDE9FB);

  static const String _collegeName = activeCollegeName;

  void _openRoleSelection(BuildContext context, {required bool isSignup}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoleSelectPage(isSignup: isSignup),
      ),
    );
  }

  Widget _buildTopBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _burntOrange,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _burntOrange.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Text(
        'PARENT VERIFICATION SYSTEM',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 11,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildCollegePhoto() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Image.asset(
          'assets/images/clg.jpg',
          width: double.infinity,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          errorBuilder: (context, error, stackTrace) => Container(
            color: const Color(0xFFEAF0FB),
            alignment: Alignment.center,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.account_balance_rounded, size: 60, color: _navy),
                SizedBox(height: 12),
                Text(
                  'College photo unavailable',
                  style: TextStyle(color: _navy, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollegeName() {
    return const Text(
      _collegeName,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: _navy,
        fontSize: 17,
        fontWeight: FontWeight.w800,
        height: 1.35,
      ),
    );
  }

  Widget _buildLoginButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: () => _openRoleSelection(context, isSignup: false),
        style: ElevatedButton.styleFrom(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          elevation: 6,
          shadowColor: _navy.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Text(
          'LOGIN',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }

  Widget _buildSignupButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: () => _openRoleSelection(context, isSignup: true),
        style: OutlinedButton.styleFrom(
          foregroundColor: _navy,
          side: const BorderSide(color: _navy, width: 1.8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          backgroundColor: Colors.white.withValues(alpha: 0.35),
        ),
        child: const Text(
          'SIGN UP',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final photoHeight = screenWidth > 600 ? 320.0 : 260.0;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_paleTop, _paleBottom],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -30,
              right: -40,
              child: _backgroundCircle(120, _navy.withValues(alpha: 0.06)),
            ),
            Positioned(
              top: 110,
              left: -50,
              child: _backgroundCircle(
                140,
                _burntOrange.withValues(alpha: 0.05),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        Center(child: _buildTopBadge()),
                        const SizedBox(height: 14),
                        SizedBox(height: photoHeight, child: _buildCollegePhoto()),
                        const SizedBox(height: 18),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: _buildCollegeName(),
                        ),
                        const SizedBox(height: 20),
                        _buildLoginButton(context),
                        const SizedBox(height: 12),
                        _buildSignupButton(context),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _backgroundCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}
