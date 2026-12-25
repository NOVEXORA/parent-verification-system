import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const HostelManagementApp());
}

class HostelManagementApp extends StatelessWidget {
  const HostelManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Parent Verification System',

      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',

        // Background
        scaffoldBackgroundColor: Colors.white,

        // Main Color Scheme
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1D2B64),
          brightness: Brightness.light,
        ),

        // AppBar
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1D2B64),
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),

        // Cards
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 4,
          shadowColor: Colors.black12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),

        // Buttons
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1D2B64),
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 55),
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),

        // Floating Button
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF1D2B64),
          foregroundColor: Colors.white,
        ),

        // Input Fields
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF4F6FB),

          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: Colors.grey.shade300,
            ),
          ),

          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(14),
            ),
            borderSide: BorderSide(
              color: Color(0xFF1D2B64),
              width: 2,
            ),
          ),

          prefixIconColor: Color(0xFF1D2B64),

          labelStyle: const TextStyle(
            color: Color(0xFF1D2B64),
          ),
        ),

        // Drawer
        drawerTheme: const DrawerThemeData(
          backgroundColor: Colors.white,
        ),

        // Icons
        iconTheme: const IconThemeData(
          color: Color(0xFF1D2B64),
        ),

        // Divider
        dividerColor: Color(0xFFD9E3F0),

        // Progress Indicator
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Color(0xFF1D2B64),
        ),

        // Checkbox
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStatePropertyAll(
            Color(0xFF1D2B64),
          ),
        ),

        // Switch
        switchTheme: const SwitchThemeData(
          thumbColor: WidgetStatePropertyAll(
            Color(0xFF1D2B64),
          ),
          trackColor: WidgetStatePropertyAll(
            Color(0xFFFF9800),
          ),
        ),
      ),

      home: const SplashScreen(),
    );
  }
}