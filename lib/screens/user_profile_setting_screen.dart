import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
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
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter password to confirm changes:'),
            TextField(controller: _passwordController, obscureText: true),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              // Hash input password to compare with database
              var bytes = utf8.encode(_passwordController.text);
              var digest = sha256.convert(bytes).toString();

              final db = await DatabaseHelper.instance.database;
              final result = await db.query('users', where: 'id = ? AND pwd_hash = ?', whereArgs: [widget.currentUserId, digest]);

              if (!context.mounted) return; // Guard against unmounted context

              if (result.isNotEmpty) {
                Navigator.pop(context); // Close dialog on success
                onConfirm(); // Execute save function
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false),
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            const Text('Personal Info', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Name',
                  hintText: _existingName,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                )
            ),
            TextField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email',
                  hintText: _existingEmail,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                )
            ),
            const SizedBox(height: 10),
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
            const Divider(height: 40, thickness: 2),
            const Text('API Keys', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ..._platforms.map((p) {
              String pId = p['id'] as String;
              String pName = p['name_display'] as String;
              bool isEditable = _isKeyEditable[pId] ?? false;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _apiKeyControllers[pId],
                        readOnly: !isEditable,
                        decoration: InputDecoration(
                          labelText: '$pName API Key',
                          filled: !isEditable,
                          fillColor: Colors.grey[200],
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
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey, foregroundColor: Colors.white),
                child: const Text('Save API Keys'),
              ),
            )
          ],
        ),
      ),
    );
  }
}
