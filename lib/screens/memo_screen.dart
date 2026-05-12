import 'package:flutter/material.dart';
import '../database_helper.dart';
import '../models/memo.dart';
import 'login_screen.dart';

class MemoScreen extends StatefulWidget {
  final int currentUserId;
  final Memo? existingMemo; // Add this parameter to allow reading/editing

  const MemoScreen({
    super.key,
    required this.currentUserId,
    this.existingMemo,
  });

  @override
  State<MemoScreen> createState() => _MemoScreenState();
}

class _MemoScreenState extends State<MemoScreen> {
  final _contentController = TextEditingController();
  DateTime? _selectedDate;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill the form if an existing memo is passed (for reading or editing)
    if (widget.existingMemo != null) {
      _isEditing = true;
      _contentController.text = widget.existingMemo!.contents;
      if (widget.existingMemo!.dateTarget != null) {
        _selectedDate = DateTime.tryParse(widget.existingMemo!.dateTarget!);
      }
    }
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _saveMemo() async {
    if (_contentController.text.trim().isEmpty) return;

    final db = await DatabaseHelper.instance.database;

    if (_isEditing) {
      // Update existing memo
      await db.update(
        'memos',
        {
          'contents': _contentController.text.trim(),
          'date_target': _selectedDate != null ? _selectedDate!.toIso8601String().substring(0, 10) : null,
        },
        where: 'id = ?',
        whereArgs: [widget.existingMemo!.id],
      );
    } else {
      // Insert new memo
      final newMemo = Memo(
        userId: widget.currentUserId,
        contents: _contentController.text.trim(),
        dateTarget: _selectedDate != null ? _selectedDate!.toIso8601String().substring(0, 10) : null,
        createdAt: DateTime.now().toIso8601String(),
      );
      await db.insert('memos', newMemo.toMap());
    }

    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Read / Edit Memo' : 'Add Memo / Schedule'),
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
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Expanded(
              child: TextField(
                controller: _contentController,
                decoration: const InputDecoration(
                  labelText: 'Memo / Schedule Details',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                maxLines: null, // Allow expanding to read large memos easily
                expands: true,
                textAlignVertical: TextAlignVertical.top,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                    _selectedDate == null
                        ? 'No Date Selected'
                        : 'Target Date: ${_selectedDate!.toIso8601String().substring(0, 10)}'
                ),
                const Spacer(),
                ElevatedButton(
                    onPressed: _pickDate,
                    child: const Text('Pick Date')
                ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saveMemo,
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50)
              ),
              child: Text(_isEditing ? 'Update' : 'Save'),
            )
          ],
        ),
      ),
    );
  }
}
