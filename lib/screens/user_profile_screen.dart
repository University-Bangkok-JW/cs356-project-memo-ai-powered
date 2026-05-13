import 'package:flutter/material.dart';
import 'dart:ui'; // Required for ImageFilter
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
          title: const Text('User Profile'),
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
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
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(40),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.account_circle, size: 100, color: Colors.black54),
                        const SizedBox(height: 20),
                        Text(
                            _name,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)
                        ),
                        const SizedBox(height: 10),
                        Text(
                            _email,
                            style: const TextStyle(fontSize: 16, color: Colors.black54)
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
