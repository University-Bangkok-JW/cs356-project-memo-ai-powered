import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../database_helper.dart';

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

  Future<void> _handleRegister() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      setState(() {
        _isLoading = true;
      });

      final db = await DatabaseHelper.instance.database;
      String lowerName = _name.trim().toLowerCase();
      String lowerEmail = _email.trim().toLowerCase();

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
        return;
      }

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
        return;
      }

      String now = DateTime.now().toIso8601String();

      // Hash the password using SHA-256 for security
      var bytes = utf8.encode(_pwdController.text);
      var hashedPwd = sha256.convert(bytes).toString();

      await db.insert('users', {
        'name_display': lowerName,
        'pwd_hash': hashedPwd,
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
