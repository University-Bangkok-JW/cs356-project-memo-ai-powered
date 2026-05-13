import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:ui';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../database_helper.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pwdController = TextEditingController();

  String _studentId = '';
  String _firstName = '';
  String _lastName = '';
  String _email = '';
  bool _isLoading = false;
  bool _isCloudAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkCloudStatus();
  }

  // Check if the Cloud API is reachable
  Future<void> _checkCloudStatus() async {
    try {
      final response = await http.get(
        Uri.parse('https://cs356.azurewebsites.net'),
      ).timeout(const Duration(seconds: 3));

      if (mounted) {
        setState(() {
          _isCloudAvailable = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCloudAvailable = false;
        });
      }
    }
  }

  Future<void> _handleRegister() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      setState(() {
        _isLoading = true;
      });

      // Re-verify cloud status just before attempting to register
      await _checkCloudStatus();

      if (_isCloudAvailable) {
        try {
          await _performApiRegister();
        } catch (e) {
          // Fallback to local registration if API throws an exception
          await _performLocalRegister();
        }
      } else {
        // Perform local registration if cloud is offline
        await _performLocalRegister();
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _performApiRegister() async {
    final url = Uri.parse('https://cs356.azurewebsites.net/api/account/v1/register');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'studentId': _studentId.trim(),
        'password': _pwdController.text,
        'email': _email.trim(),
        'firstName': _firstName.trim(),
        'lastName': _lastName.trim()
      }),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode == 201) {
      _showSuccess('Registration successful via API! Please login.');
      if (mounted) Navigator.pop(context);
    } else if (response.statusCode == 400) {
      final data = jsonDecode(response.body);
      _showError(data['message'] ?? 'Email already exists or invalid data.');
    } else {
      _showError('Server error. Please try again.');
    }
  }

  Future<void> _performLocalRegister() async {
    final db = await DatabaseHelper.instance.database;
    String lowerName = '$_firstName $_lastName'.trim().toLowerCase();
    String lowerEmail = _email.trim().toLowerCase();

    // Fallback: If names are empty due to local usage, use email prefix
    if (lowerName.isEmpty) lowerName = lowerEmail.split('@').first;

    final existingName = await db.query(
      'users',
      where: 'name_display = ?',
      whereArgs: [lowerName],
    );

    if (existingName.isNotEmpty) {
      _showError('Offline Mode: Name already exists! Please choose another.');
      return;
    }

    final existingEmail = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [lowerEmail],
    );

    if (existingEmail.isNotEmpty) {
      _showError('Offline Mode: Email already exists! Please use another email.');
      return;
    }

    String now = DateTime.now().toIso8601String();

    var bytes = utf8.encode(_pwdController.text);
    var hashedPwd = sha256.convert(bytes).toString();

    await db.insert('users', {
      'name_display': lowerName,
      'pwd_hash': hashedPwd,
      'email': lowerEmail,
      'created_at': now,
      'updated_at': now,
    });

    _showSuccess('Offline Mode: Registration successful! Please login.');
    if (mounted) Navigator.pop(context);
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  void _showSuccess(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.green),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('Register'),
          actions: [
            if (_isCloudAvailable)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Icon(Icons.cloud, color: Colors.blueAccent),
              ),
          ],
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  padding: const EdgeInsets.all(24.0),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                  ),
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      children: [
                        const Icon(Icons.person_add_alt_1, size: 64, color: Colors.black54),
                        const SizedBox(height: 20),
                        TextFormField(
                          decoration: const InputDecoration(labelText: 'Student ID'),
                          validator: (value) => value!.isEmpty ? 'Student ID cannot be empty' : null,
                          onSaved: (val) => _studentId = val!,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          decoration: const InputDecoration(labelText: 'First Name'),
                          validator: (value) => value!.isEmpty ? 'First Name cannot be empty' : null,
                          onSaved: (val) => _firstName = val!,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          decoration: const InputDecoration(labelText: 'Last Name'),
                          validator: (value) => value!.isEmpty ? 'Last Name cannot be empty' : null,
                          onSaved: (val) => _lastName = val!,
                        ),
                        const SizedBox(height: 16),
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
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _pwdController,
                          decoration: const InputDecoration(labelText: 'Password'),
                          obscureText: true,
                          validator: (value) => value!.isEmpty ? 'Password cannot be empty' : null,
                        ),
                        const SizedBox(height: 16),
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}
