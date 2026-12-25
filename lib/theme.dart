import 'package:flutter/material.dart';


class AppTheme {
  AppTheme._();

  static const navy = Color(0xFF14213D);
  static const navyMuted = Color(0xFFA8B3C9);
  static const cardBorder = Color(0xFFE4E4E0);
  static const eyebrowGray = Color(0xFF888780);
  static const chevronGray = Color(0xFFB4B2A9);
  static const bodyBg = Color(0xFFF4F6FB);

  // Role/status tint pairs: light background + matching darker icon color.
  static const tintBlueBg = Color(0xFFE6F1FB);
  static const tintBlueFg = Color(0xFF185FA5);

  static const tintGreenBg = Color(0xFFEAF3DE);
  static const tintGreenFg = Color(0xFF3B6D11);

  static const tintAmberBg = Color(0xFFFAEEDA);
  static const tintAmberFg = Color(0xFF854F0B);

  static const tintCoralBg = Color(0xFFFAECE7);
  static const tintCoralFg = Color(0xFF993C1D);

  static const tintRedBg = Color(0xFFFCEBEB);
  static const tintRedFg = Color(0xFFA32D2D);

  static const tintPurpleBg = Color(0xFFEEEDFE);
  static const tintPurpleFg = Color(0xFF534AB7);

  /// Standard menu/list card decoration used throughout the app.
  static BoxDecoration get cardDecoration => BoxDecoration(
        color: Colors.white,
        border: Border.all(color: cardBorder, width: 0.5),
        borderRadius: BorderRadius.circular(14),
      );

  static BoxDecoration tintIconBox(Color bg) => BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      );
}