import 'package:flutter/material.dart';
import '../database_helper.dart';
import 'user_profile_setting_screen.dart';
import 'login_screen.dart';

class UserProfileScreen extends StatefulWidget {
  final int currentUserId;
  const UserProfileScreen({super.key, required this.currentUserId});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  String _name = '';
  String _email = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'users',
      columns: ['name_display', 'email'],
      where: 'id = ?',
      whereArgs: [widget.currentUserId],
    );

    if (maps.isNotEmpty) {
      setState(() {
        _name = maps.first['name_display'] as String;
        _email = maps.first['email'] as String;
        _isLoading = false;
      });
    } else {
      setState(() {
        _name = 'Unknown User';
        _email = 'No Email Found';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('User Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
            ),
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.account_circle, size: 100, color: Colors.blueGrey),
            const SizedBox(height: 20),
            Text(
                _name,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)
            ),
            const SizedBox(height: 10),
            Text(
                _email,
                style: const TextStyle(fontSize: 16, color: Colors.grey)
            ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              icon: const Icon(Icons.settings),
              label: const Text('Go to Profile Settings'),
              onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => UserProfileSettingScreen(currentUserId: widget.currentUserId)
                    )
                ).then((_) {
                  // Reload data in case the name/email changed
                  setState(() {
                    _isLoading = true;
                  });
                  _loadUserData();
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
