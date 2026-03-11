import 'package:flutter/material.dart';
import '../database_helper.dart';
import 'register_screen.dart';
import 'dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  String _loginId = '';
  String _password = '';
  bool _isLoading = false;

  /// Authenticates the user by looking up the provided login ID/email and password.
  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      setState(() {
        _isLoading = true;
      });

      final db = await DatabaseHelper.instance.database;

      // Normalize the login ID to lowercase before searching the database.
      String searchId = _loginId.trim().toLowerCase();

      // Search for a user by email or name_display with the matching password.
      final result = await db.query(
        'users',
        where: '(email = ? OR name_display = ?) AND pwd_hash = ?',
        whereArgs: [searchId, searchId, _password],
      );

      setState(() {
        _isLoading = false;
      });

      if (result.isNotEmpty) {
        int userId = result.first['id'] as int;
        if (mounted) {
          Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => DashboardScreen(currentUserId: userId))
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invalid User ID, Email, or Password!'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  /// Builds the login screen form.
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'User ID or Email'),
                keyboardType: TextInputType.emailAddress,
                validator: (value) => value!.isEmpty ? 'Enter User ID or Email' : null,
                onSaved: (val) => _loginId = val!,
              ),
              const SizedBox(height: 16),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
                validator: (value) => value!.isEmpty ? 'Enter Password' : null,
                onSaved: (val) => _password = val!,
              ),
              const SizedBox(height: 24),
              _isLoading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                onPressed: _handleLogin,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Login', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RegisterScreen())
                ),
                child: const Text('Create an account (Register)'),
              )
            ],
          ),
        ),
      ),
    );
  }
}
