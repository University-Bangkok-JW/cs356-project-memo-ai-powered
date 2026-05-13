import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:ui'; // Required for ImageFilter
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../database_helper.dart';
import 'login_screen.dart';

class UserProfileSettingScreen extends StatefulWidget {
  final int currentUserId;
  const UserProfileSettingScreen({super.key, required this.currentUserId});

  @override
  State<UserProfileSettingScreen> createState() => _UserProfileSettingScreenState();
}

class _UserProfileSettingScreenState extends State<UserProfileSettingScreen> {
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  String _existingName = '';
  String _existingEmail = '';
  List<Map<String, dynamic>> _platforms = [];
  final Map<String, TextEditingController> _apiKeyControllers = {};
  final Map<String, bool> _isKeyEditable = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = await DatabaseHelper.instance.database;
    final userMaps = await db.query('users', where: 'id = ?', whereArgs: [widget.currentUserId]);

    if (userMaps.isNotEmpty) {
      _existingName = userMaps.first['name_display'] as String;
      _existingEmail = userMaps.first['email'] as String;
    }

    final platforms = await db.query('platforms');
    final apiKeys = await db.query('user_api_keys', where: 'user_id = ?', whereArgs: [widget.currentUserId]);

    Map<String, String> existingKeys = {};
    for (var row in apiKeys) {
      existingKeys[row['platform_id'] as String] = row['token_hash'] as String;
    }

    for (var p in platforms) {
      String pId = p['id'] as String;
      bool hasKey = existingKeys.containsKey(pId);
      _apiKeyControllers[pId] = TextEditingController(
          text: hasKey ? '*' * 30 : ''
      );
      _isKeyEditable[pId] = false;
    }

    setState(() {
      _platforms = platforms;
      _isLoading = false;
    });
  }

  void _showConfirmDialog({required String title, required VoidCallback onConfirm}) {
    _passwordController.clear();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white.withValues(alpha: 0.9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Colors.white)),
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter password to confirm changes:'),
            const SizedBox(height: 10),
            TextField(controller: _passwordController, obscureText: true),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              String inputPwd = _passwordController.text;
              if (inputPwd.isEmpty) return;

              final db = await DatabaseHelper.instance.database;
              final userMaps = await db.query('users', where: 'id = ?', whereArgs: [widget.currentUserId]);

              if (userMaps.isEmpty) return;

              String pwdHash = userMaps.first['pwd_hash'] as String;
              String email = userMaps.first['email'] as String;

              bool isPasswordCorrect = false;

              // Check if user is managed by Cloud API
              if (pwdHash == 'API_MANAGED_ACCOUNT') {
                try {
                  final url = Uri.parse('https://cs356.azurewebsites.net/api/account/v1/login');
                  final response = await http.post(
                    url,
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      'email': email,
                      'password': inputPwd
                    }),
                  ).timeout(const Duration(seconds: 10));

                  if (response.statusCode == 200) {
                    final data = jsonDecode(response.body);
                    if (data['is_success'] == true) {
                      isPasswordCorrect = true;
                    }
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cloud unavailable! Cannot verify password.'), backgroundColor: Colors.red)
                    );
                  }
                  return;
                }
              } else {
                // Local SQLite verification fallback
                var bytes = utf8.encode(inputPwd);
                var digest = sha256.convert(bytes).toString();
                if (digest == pwdHash) {
                  isPasswordCorrect = true;
                }
              }

              if (!context.mounted) return;

              if (isPasswordCorrect) {
                Navigator.pop(context);
                onConfirm();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Incorrect Password!'), backgroundColor: Colors.red)
                );
              }
            },
            child: const Text('Confirm'),
          )
        ],
      ),
    );
  }

  Future<void> _savePersonalInfo() async {
    final db = await DatabaseHelper.instance.database;
    String now = DateTime.now().toIso8601String();

    String finalName = _nameController.text.trim().isNotEmpty ? _nameController.text.trim().toLowerCase() : _existingName;
    String finalEmail = _emailController.text.trim().isNotEmpty ? _emailController.text.trim().toLowerCase() : _existingEmail;

    if (_nameController.text.trim().isNotEmpty || _emailController.text.trim().isNotEmpty) {
      final checkUser = await db.query(
        'users',
        where: '(email = ? OR name_display = ?) AND id != ?',
        whereArgs: [finalEmail, finalName, widget.currentUserId],
      );
      if (checkUser.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Error: Name/User ID or Email already exists!'),
            backgroundColor: Colors.red,
          ));
        }
        return;
      }
    }

    await db.update(
      'users',
      {
        'name_display': finalName,
        'email': finalEmail,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [widget.currentUserId],
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Personal info updated successfully!')));
      Navigator.pop(context);
    }
  }

  Future<void> _saveApiKeys() async {
    final db = await DatabaseHelper.instance.database;
    String now = DateTime.now().toIso8601String();

    for (var pId in _apiKeyControllers.keys) {
      if (_isKeyEditable[pId] == true) {
        String newKey = _apiKeyControllers[pId]!.text.trim();
        if (newKey.isNotEmpty && newKey != '*' * 30) {
          final existing = await db.query('user_api_keys', where: 'user_id = ? AND platform_id = ?', whereArgs: [widget.currentUserId, pId]);

          if (existing.isEmpty) {
            await db.insert('user_api_keys', {
              'user_id': widget.currentUserId,
              'platform_id': pId,
              'token_hash': newKey,
              'created_at': now,
            });
          } else {
            await db.update(
              'user_api_keys',
              {
                'token_hash': newKey,
                'updated_at': now,
              },
              where: 'user_id = ? AND platform_id = ?',
              whereArgs: [widget.currentUserId, pId],
            );
          }
        }
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('API Keys updated successfully!')));
      setState(() {
        _loadData();
      });
    }
  }

  Widget _buildGlassContainer({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
          ),
          child: child,
        ),
      ),
    );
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
          title: const Text('Settings'),
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false),
            )
          ],
        ),
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              _buildGlassContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Personal Info', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    TextField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Name',
                          hintText: _existingName,
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        )
                    ),
                    const SizedBox(height: 16),
                    TextField(
                        controller: _emailController,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          hintText: _existingEmail,
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                        )
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: () => _showConfirmDialog(
                            title: 'Update Personal Info',
                            onConfirm: _savePersonalInfo
                        ),
                        child: const Text('Save Personal Info'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _buildGlassContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('API Keys', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    ..._platforms.map((p) {
                      String pId = p['id'] as String;
                      String pName = p['name_display'] as String;
                      bool isEditable = _isKeyEditable[pId] ?? false;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _apiKeyControllers[pId],
                                readOnly: !isEditable,
                                decoration: InputDecoration(
                                  labelText: '$pName API Key',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _isKeyEditable[pId] = !isEditable;
                                  if (_isKeyEditable[pId] == true && _apiKeyControllers[pId]!.text == '*' * 30) {
                                    _apiKeyControllers[pId]!.clear();
                                  }
                                });
                              },
                              child: Text(isEditable ? 'Cancel' : 'Change'),
                            )
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: () => _showConfirmDialog(
                            title: 'Update API Keys',
                            onConfirm: _saveApiKeys
                        ),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.8)),
                        child: const Text('Save API Keys', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
