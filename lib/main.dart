import 'package:flutter/material.dart';
import 'screens/login_screen.dart';

/// Entry point that launches the Flutter application.
void main() {
  runApp(const MyApp());
}

/// A simple app shell that configures the theme and home screen.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  /// Builds the MaterialApp that hosts the login screen.
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Memo App',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const LoginScreen(),
    );
  }
}
