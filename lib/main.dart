import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';

/// Entry point that launches the Flutter application.
void main() async {
  // Ensure that plugin services are initialized so that SharedPreferences can be used
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final userId = prefs.getInt('userId');
  final loginTimeStr = prefs.getString('loginTime');

  bool isLoggedIn = false;

  // Check if user credentials exist and if they are within the 30-day window
  if (userId != null && loginTimeStr != null) {
    final loginTime = DateTime.parse(loginTimeStr);
    if (DateTime.now().difference(loginTime).inDays < 30) {
      isLoggedIn = true;
    } else {
      // Session expired (30 days passed), remove data
      await prefs.remove('userId');
      await prefs.remove('loginTime');
    }
  }

  runApp(MyApp(isLoggedIn: isLoggedIn, userId: userId));
}

/// A simple app shell that configures the glass theme and home screen.
class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  final int? userId;

  const MyApp({super.key, required this.isLoggedIn, this.userId});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Memo App',
      theme: ThemeData(
        primaryColor: Colors.white,
        scaffoldBackgroundColor: Colors.transparent, // Required for gradient background
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: Colors.black87),
          titleTextStyle: TextStyle(color: Colors.black87, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.6),
            foregroundColor: Colors.black87,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.black87,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: Colors.black87),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.4),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.black54, width: 1.5),
          ),
          labelStyle: const TextStyle(color: Colors.black87),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: Colors.white.withValues(alpha: 0.6),
          foregroundColor: Colors.black87,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
          ),
        ),
      ),
      home: isLoggedIn && userId != null
          ? DashboardScreen(currentUserId: userId!)
          : const LoginScreen(),
    );
  }
}
