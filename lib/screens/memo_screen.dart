import 'package:flutter/material.dart';
import 'dart:ui'; // Required for ImageFilter
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart'; // Require geolocator package in pubspec.yaml

import '../models/memo.dart';
import '../models/platform.dart';
import '../models/ai_model.dart';
import '../models/user_api_key.dart';
import '../models/deepseek_response.dart';
import '../screens/geo_location.dart'; // Added GeoLocation model import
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
  final _locationTargetController = TextEditingController();
  DateTime? _selectedDate;

  // Variables to handle edit state
  bool _isEditMode = false;
  bool _isNewMemo = true;
  String _originalText = '';
  DateTime? _originalDate;

  // New Features Variables
  String? _selectedTag;
  String? _location; // Saved Location
  bool _isProcessingAI = false;
  bool _isSaving = false; // Flag to bypass pop confirmation on save

  // Added 'AI Gen' as the first option
  final List<String> _availableTags = [
    'AI Gen', 'Work', 'Personal', 'Ideas', 'Shopping', 'Spend',
    'Revenue', 'Urgent', 'In Progress', 'Finance',
    'Health', 'Learning', 'Meeting', 'Other'
  ];

  @override
  void initState() {
    super.initState();
    if (widget.existingMemo != null) {
      _isNewMemo = false;
      _isEditMode = false; // Initially read-only when viewing existing memo

      _originalText = widget.existingMemo!.contents;
      _contentController.text = _originalText;
      _selectedTag = widget.existingMemo!.tag;
      _location = widget.existingMemo!.location;
      _locationTargetController.text = widget.existingMemo!.locationTarget ?? '';

      if (widget.existingMemo!.dateTarget != null) {
        _originalDate = DateTime.tryParse(widget.existingMemo!.dateTarget!);
        _selectedDate = _originalDate;
      }
    } else {
      _isNewMemo = true;
      _isEditMode = true; // Editable immediately when creating new memo
      _fetchLocation();
    }
  }

  @override
  void dispose() {
    _contentController.dispose();
    _locationTargetController.dispose();
    super.dispose();
  }

  /// Shows a confirmation dialog before exiting the memo screen.
  Future<bool> _showExitConfirmationDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white.withValues(alpha: 0.9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Confirm Exit', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to exit? Any unsaved changes will be lost.'),
        actions: [
          // Continue Button (Stay) - Green color with Silver Transparent background
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFC0C0C0).withValues(alpha: 0.3), // Silver Transparent
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continue', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(width: 8),
          // Exit Button - Red color with Silver Transparent background
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFC0C0C0).withValues(alpha: 0.3), // Silver Transparent
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Exit', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// Fetches the user's current location automatically using the GeoLocation model.
  Future<void> _fetchLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    if (permission == LocationPermission.deniedForever) return;

    try {
      Position position = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          // Utilizing the newly created GeoLocation model
          GeoLocation geoLoc = GeoLocation(latitude: position.latitude, longitude: position.longitude);
          _location = geoLoc.toString();
        });
      }
    } catch (e) {
      debugPrint("Could not fetch location: $e");
    }
  }

  /// Makes a generic call to the user's active AI model
  Future<String?> _callAI(String prompt) async {
    final platforms = await Platform.getAll();
    if (platforms.isEmpty) return null;
    final platformId = platforms.first.id;

    final models = await AiModel.getByPlatform(platformId);
    if (models.isEmpty) return null;
    final model = models.first.model;

    final apiKeyModel = await UserApiKey.getByPlatform(widget.currentUserId, platformId);
    if (apiKeyModel == null) return null;

    String endpoint;
    switch (platformId) {
      case 'openai': endpoint = 'https://api.openai.com/v1/chat/completions'; break;
      case 'openrouter': endpoint = 'https://openrouter.ai/api/v1/chat/completions'; break;
      case 'deepseek':
      default: endpoint = 'https://api.deepseek.com/chat/completions'; break;
    }

    try {
      var response = await http.post(
          Uri.parse(endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${apiKeyModel.tokenHash}',
          },
          body: jsonEncode({
            "model": model,
            "messages": [{"role": "user", "content": prompt}],
            "temperature": 0.3
          })
      );

      if (response.statusCode == 200) {
        var data = jsonDecode(utf8.decode(response.bodyBytes));
        var dsResponse = DeepseekResponse.fromJson(data);
        if (dsResponse.choices.isNotEmpty) {
          return dsResponse.choices[0].message.content;
        }
      }
    } catch (e) {
      debugPrint("AI Error: $e");
    }
    return null;
  }

  /// Asks AI to fix the grammar of the current text.
  Future<void> _fixGrammar() async {
    if (_contentController.text.trim().isEmpty) return;
    setState(() => _isProcessingAI = true);

    String prompt = "Fix the grammar of the following text. Respond ONLY with the corrected text, no extra words, explanations or markdown formatting:\n\n${_contentController.text}";
    String? fixedText = await _callAI(prompt);

    if (mounted) {
      setState(() {
        _isProcessingAI = false;
        if (fixedText != null && fixedText.isNotEmpty) {
          _contentController.text = fixedText.trim();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to fix grammar or API key missing.")));
        }
      });
    }
  }

  Future<void> _pickDate() async {
    if (!_isEditMode) return;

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

  void _cancelEdit() {
    setState(() {
      _isEditMode = false;
      _contentController.text = _originalText;
      _selectedDate = _originalDate;
      _selectedTag = widget.existingMemo!.tag;
      _locationTargetController.text = widget.existingMemo!.locationTarget ?? '';
    });
  }

  /// Saves the memo to the database.
  Future<void> _saveMemo() async {
    if (_contentController.text.trim().isEmpty) return;

    setState(() {
      _isProcessingAI = true;
      _isSaving = true;
    });

    // AI Auto Tagging
    if (_selectedTag == null || _selectedTag == 'AI Gen') {
      List<String> assignableTags = _availableTags.where((t) => t != 'AI Gen').toList();
      String prompt = "Categorize the following text into exactly ONE of these tags: ${assignableTags.join(', ')}. Respond ONLY with the exact tag name, nothing else:\n\n${_contentController.text}";
      String? aiTag = await _callAI(prompt);

      if (aiTag != null) {
        String cleanedTag = aiTag.replaceAll(RegExp(r'[^a-zA-Z\s]'), '').trim();
        _selectedTag = assignableTags.contains(cleanedTag) ? cleanedTag : 'Other';
      } else {
        _selectedTag = 'Other';
      }
    }

    String? locationTarget = _locationTargetController.text.trim().isNotEmpty ? _locationTargetController.text.trim() : null;

    if (!_isNewMemo) {
      await Memo.update(
        widget.existingMemo!.id!,
        _contentController.text.trim(),
        _selectedDate?.toIso8601String().substring(0, 10),
        _selectedTag,
        _location,
        locationTarget,
      );
    } else {
      final newMemo = Memo(
        userId: widget.currentUserId,
        contents: _contentController.text.trim(),
        dateTarget: _selectedDate?.toIso8601String().substring(0, 10),
        tag: _selectedTag,
        location: _location,
        locationTarget: locationTarget,
        createdAt: DateTime.now().toIso8601String(),
      );
      await Memo.insert(newMemo);
    }

    if (mounted) {
      setState(() => _isProcessingAI = false);
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _isSaving, // Allow pop without dialog only when saving
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showExitConfirmationDialog();
        if (shouldPop && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Container(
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
            title: Text(_isNewMemo ? 'Add Memo' : (_isEditMode ? 'Edit Memo' : 'Read Memo')),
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
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Main Text Area
                        Expanded(
                          child: TextField(
                            controller: _contentController,
                            readOnly: !_isEditMode || _isProcessingAI,
                            decoration: const InputDecoration(
                              labelText: 'Memo Details',
                              alignLabelWithHint: true,
                            ),
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Upper Row: Tags and Grammar Tool
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Tag Selector
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        isExpanded: true,
                                        hint: const Text("Select Tag", style: TextStyle(fontSize: 13)),
                                        value: _selectedTag,
                                        icon: const Icon(Icons.local_offer, size: 16),
                                        onChanged: _isEditMode && !_isProcessingAI ? (String? newValue) {
                                          setState(() => _selectedTag = newValue);
                                        } : null,
                                        items: _availableTags.map<DropdownMenuItem<String>>((String value) {
                                          return DropdownMenuItem<String>(
                                            value: value,
                                            child: Text(value, style: const TextStyle(fontSize: 14)),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ),
                                  if (_isEditMode && (_selectedTag == null || _selectedTag == 'AI Gen'))
                                    const Padding(
                                      padding: EdgeInsets.only(top: 4.0),
                                      child: Text(
                                        "Auto AI Tag on save",
                                        style: TextStyle(fontSize: 11, color: Colors.blueGrey, fontStyle: FontStyle.italic),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Fix Grammar Button
                            if (_isEditMode)
                              Expanded(
                                flex: 1,
                                child: ElevatedButton(
                                  onPressed: _isProcessingAI ? null : _fixGrammar,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    backgroundColor: Colors.blueAccent.withValues(alpha: 0.1),
                                  ),
                                  child: _isProcessingAI
                                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Text("Fix Grammar", style: TextStyle(fontSize: 12), textAlign: TextAlign.center),
                                ),
                              )
                            else
                              const Spacer(flex: 1),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Lower Row: Locations (Saved & Target)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Saved Location Display
                            Expanded(
                              flex: 1,
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.gps_fixed, color: Colors.redAccent, size: 16),
                                    const SizedBox(height: 4),
                                    const Text("Saved Location", style: TextStyle(fontSize: 10, color: Colors.black54)),
                                    const SizedBox(height: 2),
                                    Text(
                                      _location ?? "No Loc",
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Booking/Target Location Input
                            Expanded(
                              flex: 1,
                              child: TextField(
                                controller: _locationTargetController,
                                readOnly: !_isEditMode || _isProcessingAI,
                                style: const TextStyle(fontSize: 14),
                                decoration: InputDecoration(
                                  labelText: 'Booking Location',
                                  hintText: 'Where to book?',
                                  prefixIcon: const Icon(Icons.location_on, size: 20),
                                  contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                  fillColor: Colors.white.withValues(alpha: 0.5),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.8)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.8)),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Bottom Section: Date Picker
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month, color: Colors.black87),
                            const SizedBox(width: 10),
                            Text(
                              _selectedDate == null
                                  ? 'No Date Selected'
                                  : 'Target: ${_selectedDate!.toIso8601String().substring(0, 10)}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const Spacer(),
                            if (_isEditMode)
                              ElevatedButton(
                                  onPressed: _isProcessingAI ? null : _pickDate,
                                  child: const Text('Pick Date')
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Save / Edit / Cancel Buttons
                  if (_isNewMemo)
                    ElevatedButton(
                      onPressed: _isProcessingAI ? null : _saveMemo,
                      style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                      child: _isProcessingAI ? const Text('Saving...') : const Text('Save'),
                    )
                  else if (!_isEditMode)
                    ElevatedButton(
                      onPressed: () => setState(() => _isEditMode = true),
                      style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                      child: const Text('Edit'),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isProcessingAI ? null : _cancelEdit,
                            style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isProcessingAI ? null : _saveMemo,
                            style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                            child: _isProcessingAI ? const Text('Saving...') : const Text('Save'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
