import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:ui';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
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

  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      setState(() {
        _isLoading = true;
      });

      // Re-verify cloud status just before attempting to login
      await _checkCloudStatus();

      if (_isCloudAvailable) {
        try {
          await _performApiLogin();
        } catch (e) {
          // Fallback to local login if API throws an exception
          await _performLocalLogin();
        }
      } else {
        // Perform local login if cloud is offline
        await _performLocalLogin();
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _performApiLogin() async {
    final url = Uri.parse('https://cs356.azurewebsites.net/api/account/v1/login');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': _loginId.trim(),
        'password': _password
      }),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['is_success'] == true) {
        String profileId = data['profile_id'];

        // Fetch user profile to sync with local database
        final profileUrl = Uri.parse('https://cs356.azurewebsites.net/api/account/v1/profile?id=$profileId');
        final profileRes = await http.get(profileUrl).timeout(const Duration(seconds: 10));

        int userId = -1;
        final db = await DatabaseHelper.instance.database;
        String now = DateTime.now().toIso8601String();

        if (profileRes.statusCode == 200) {
          final profileData = jsonDecode(profileRes.body);
          String email = profileData['email'] ?? _loginId.trim().toLowerCase();
          String firstName = profileData['firstName'] ?? '';
          String lastName = profileData['lastName'] ?? '';
          String nameDisplay = '$firstName $lastName'.trim();
          if (nameDisplay.isEmpty) nameDisplay = email;

          final existingUser = await db.query('users', where: 'email = ?', whereArgs: [email.toLowerCase()]);

          if (existingUser.isNotEmpty) {
            userId = existingUser.first['id'] as int;
          } else {
            userId = await db.insert('users', {
              'name_display': nameDisplay,
              'pwd_hash': 'API_MANAGED_ACCOUNT',
              'email': email.toLowerCase(),
              'created_at': now,
              'updated_at': now,
            });
          }
        } else {
          // Minimal fallback user creation if profile fetch fails
          final existingUser = await db.query('users', where: 'email = ?', whereArgs: [_loginId.trim().toLowerCase()]);
          if (existingUser.isNotEmpty) {
            userId = existingUser.first['id'] as int;
          } else {
            userId = await db.insert('users', {
              'name_display': _loginId.trim(),
              'pwd_hash': 'API_MANAGED_ACCOUNT',
              'email': _loginId.trim().toLowerCase(),
              'created_at': now,
              'updated_at': now,
            });
          }
        }

        // Save session
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('userId', userId);
        await prefs.setString('loginTime', DateTime.now().toIso8601String());

        if (mounted) {
          Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => DashboardScreen(currentUserId: userId))
          );
        }
      } else {
        _showError(data['message'] ?? 'Login failed via API.');
      }
    } else if (response.statusCode == 401) {
      final data = jsonDecode(response.body);
      _showError(data['message'] ?? 'Invalid email or password.');
    } else {
      _showError('Server error. Please try again.');
    }
  }

  Future<void> _performLocalLogin() async {
    final db = await DatabaseHelper.instance.database;
    String searchId = _loginId.trim().toLowerCase();

    var bytes = utf8.encode(_password);
    var hashedPwd = sha256.convert(bytes).toString();

    final result = await db.query(
      'users',
      where: '(email = ? OR name_display = ?) AND pwd_hash = ?',
      whereArgs: [searchId, searchId, hashedPwd],
    );

    if (result.isNotEmpty) {
      int userId = result.first['id'] as int;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('userId', userId);
      await prefs.setString('loginTime', DateTime.now().toIso8601String());

      if (mounted) {
        Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => DashboardScreen(currentUserId: userId))
        );
      }
    } else {
      _showError('Invalid User ID, Email, or Password! (Offline Mode)');
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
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
          title: const Text('Login'),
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
          child: Center(
            child: SingleChildScrollView(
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
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_outline, size: 64, color: Colors.black54),
                          const SizedBox(height: 20),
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
