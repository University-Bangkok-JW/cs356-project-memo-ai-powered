import 'package:flutter/material.dart';
import '../database_helper.dart';
import '../models/memo.dart';

class MemoScreen extends StatefulWidget {
  final int currentUserId;
  const MemoScreen({super.key, required this.currentUserId});

  @override
  State<MemoScreen> createState() => _MemoScreenState();
}

class _MemoScreenState extends State<MemoScreen> {
  final _contentController = TextEditingController();
  DateTime? _selectedDate;

  Future<void> _pickDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _saveMemo() async {
    if (_contentController.text.trim().isEmpty) return;

    final db = await DatabaseHelper.instance.database;

    final newMemo = Memo(
      userId: widget.currentUserId,
      contents: _contentController.text.trim(),
      // Check if _selectedDate is not null before applying substring
      dateTarget: _selectedDate != null ? _selectedDate!.toIso8601String().substring(0, 10) : null,
      createdAt: DateTime.now().toIso8601String(),
    );

    await db.insert('memos', newMemo.toMap());
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Memo / Schedule')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _contentController,
              decoration: const InputDecoration(labelText: 'Memo / Schedule Details'),
              maxLines: 5,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(_selectedDate == null ? 'No Date Selected' : 'Target Date: ${_selectedDate!.toIso8601String().substring(0, 10)}'),
                const Spacer(),
                ElevatedButton(onPressed: _pickDate, child: const Text('Pick Date')),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saveMemo,
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
              child: const Text('Save'),
            )
          ],
        ),
      ),
    );
  }
}
