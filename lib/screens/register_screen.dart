import 'package:flutter/material.dart';
import '../database_helper.dart';

// Model class for Registration screen
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pwdController = TextEditingController();

  String _name = '';
  String _email = '';
  bool _isLoading = false;

  // Function to handle the registration process including sequence validation
  Future<void> _handleRegister() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      setState(() {
        _isLoading = true;
      });

      final db = await DatabaseHelper.instance.database;

      // Force the name and email to lowercase for consistent uniqueness checks.
      String lowerName = _name.trim().toLowerCase();
      String lowerEmail = _email.trim().toLowerCase();

      // Step 1: Ensure the chosen Name/User ID is not already taken.
      final existingName = await db.query(
        'users',
        where: 'name_display = ?',
        whereArgs: [lowerName],
      );

      if (existingName.isNotEmpty) {
        setState(() {
          _isLoading = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Name/User ID already exists! Please choose another.'),
                backgroundColor: Colors.red
            ),
          );
        }
        return; // Stop execution immediately if the name is duplicated.
      }

      // Step 2: Then verify that the email address is unique.
      final existingEmail = await db.query(
        'users',
        where: 'email = ?',
        whereArgs: [lowerEmail],
      );

      if (existingEmail.isNotEmpty) {
        setState(() {
          _isLoading = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Email already exists! Please use another email.'),
                backgroundColor: Colors.red
            ),
          );
        }
        return; // Stop execution immediately if the email is duplicated.
      }

      String now = DateTime.now().toIso8601String();

      // Persist the new user record once all validation passes.
      await db.insert('users', {
        'name_display': lowerName,
        'pwd_hash': _pwdController.text, // รหัสผ่านไม่บังคับพิมพ์เล็ก
        'email': lowerEmail,
        'created_at': now,
        'updated_at': now,
      });

      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Registration successful! Please login.'),
              backgroundColor: Colors.green
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  /// Builds the registration screen layout.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Name / User ID (Must be unique)'),
                validator: (value) => value!.isEmpty ? 'Name cannot be empty' : null,
                onSaved: (val) => _name = val!,
              ),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  if (value!.isEmpty) return 'Email cannot be empty';
                  if (!value.contains('@')) return 'Invalid email format';
                  return null;
                },
                onSaved: (val) => _email = val!,
              ),
              TextFormField(
                controller: _pwdController,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
                validator: (value) => value!.isEmpty ? 'Password cannot be empty' : null,
              ),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Confirm Password'),
                obscureText: true,
                validator: (value) {
                  if (value != _pwdController.text) return 'Passwords do not match';
                  return null;
                },
              ),
              const SizedBox(height: 24),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                onPressed: _handleRegister,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Register', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Already have an account? Login'),
              )
            ],
          ),
        ),
      ),
    );
  }
}
