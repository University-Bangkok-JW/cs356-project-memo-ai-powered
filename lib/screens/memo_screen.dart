import 'package:flutter/material.dart';
import 'dart:ui'; // Required for ImageFilter
import '../database_helper.dart';
import '../models/memo.dart';
import 'login_screen.dart';

class MemoScreen extends StatefulWidget {
  final int currentUserId;
  final Memo? existingMemo;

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
          title: Text(_isEditing ? 'Read / Edit Memo' : 'Add Memo / Schedule'),
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: Colors.white.withOpacity(0.1)),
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
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Expanded(
                  child: TextField(
                    controller: _contentController,
                    decoration: const InputDecoration(
                      labelText: 'Memo / Schedule Details',
                      alignLabelWithHint: true,
                    ),
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.6), width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_month, color: Colors.black87),
                          const SizedBox(width: 10),
                          Text(
                            _selectedDate == null
                                ? 'No Date Selected'
                                : 'Target: ${_selectedDate!.toIso8601String().substring(0, 10)}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Spacer(),
                          ElevatedButton(
                              onPressed: _pickDate,
                              child: const Text('Pick Date')
                          ),
                        ],
                      ),
                    ),
                  ),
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
        ),
      ),
    );
  }
}
