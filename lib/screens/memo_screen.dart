import 'package:flutter/material.dart';
import 'login_screen.dart';
import '../database_helper.dart';
import '../models/memo.dart';

class MemoScreen extends StatefulWidget {
  final int currentUserId; // Needed to link the memo to the user
  const MemoScreen({super.key, required this.currentUserId});

  @override
  State<MemoScreen> createState() => _MemoScreenState();
}

class _MemoScreenState extends State<MemoScreen> {
  final _contentController = TextEditingController();

  /// Persists the memo text to the database and navigates back once saved.
  Future<void> _saveMemo() async {
    if (_contentController.text.trim().isEmpty) return;

    final db = await DatabaseHelper.instance.database;
    final newMemo = Memo(
      userId: widget.currentUserId,
      contents: _contentController.text.trim(),
      createdAt: DateTime.now().toIso8601String(),
    );

    await db.insert('memos', newMemo.toMap());

    if (mounted) {
      // Pass 'true' back to Dashboard to trigger a refresh
      Navigator.pop(context, true);
    }
  }

  @override
  /// Builds the memo entry form for collecting new memo details.
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Memo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false),
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _contentController,
              decoration: const InputDecoration(labelText: 'Memo Details'),
              maxLines: 5,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saveMemo,
              child: const Text('Save & Back'),
            )
          ],
        ),
      ),
    );
  }
}
