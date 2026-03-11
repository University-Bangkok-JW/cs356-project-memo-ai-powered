import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/memo.dart';
import '../database_helper.dart';
import 'login_screen.dart';

class AiScreen extends StatefulWidget {
  final List<Memo> selectedMemos;
  final int currentUserId;

  const AiScreen({super.key, required this.selectedMemos, required this.currentUserId});

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  final TextEditingController _promptController = TextEditingController();
  String _aiResponse = '';
  bool _isLoading = false;

  List<Map<String, dynamic>> _platforms = [];
  List<Map<String, dynamic>> _models = [];

  String? _selectedPlatformId;
  String? _selectedModel;

  @override
  void initState() {
    super.initState();
    _loadPlatforms();
  }

  Future<void> _loadPlatforms() async {
    final db = await DatabaseHelper.instance.database;
    final platforms = await db.query('platforms');
    setState(() {
      _platforms = platforms;
      if (_platforms.isNotEmpty) {
        _selectedPlatformId = _platforms.first['id'] as String;
        _loadModels(_selectedPlatformId!);
      }
    });
  }

  Future<void> _loadModels(String platformId) async {
    final db = await DatabaseHelper.instance.database;
    final models = await db.query('models', where: 'platform_id = ? AND is_available = 1', whereArgs: [platformId]);
    setState(() {
      _models = models;
      if (_models.isNotEmpty) {
        _selectedModel = _models.first['model'] as String;
      } else {
        _selectedModel = null;
      }
    });
  }

  String _getApiEndpoint(String platformId) {
    switch (platformId) {
      case 'openai': return 'https://api.openai.com/v1/chat/completions';
      case 'openrouter': return 'https://openrouter.ai/api/v1/chat/completions';
      case 'deepseek':
      default: return 'https://api.deepseek.com/chat/completions';
    }
  }

  String _formatMemosForAI() {
    Map<String, List<Memo>> groupedMemos = {};
    for (var m in widget.selectedMemos) {
      String date = (m.createdAt != null && m.createdAt!.length >= 10)
          ? m.createdAt!.substring(0, 10)
          : 'Unknown Date';

      if (!groupedMemos.containsKey(date)) {
        groupedMemos[date] = [];
      }
      groupedMemos[date]!.add(m);
    }

    StringBuffer contextBuffer = StringBuffer();
    groupedMemos.forEach((date, memos) {
      contextBuffer.writeln(date);
      for (int i = 0; i < memos.length; i++) {
        contextBuffer.writeln("memo ${i + 1}");
        contextBuffer.writeln(memos[i].contents);
        contextBuffer.writeln();
      }
    });

    return contextBuffer.toString().trim();
  }

  Future<void> _askAI() async {
    if (_promptController.text.trim().isEmpty || _selectedPlatformId == null || _selectedModel == null) return;

    setState(() {
      _isLoading = true;
      _aiResponse = "Thinking...";
    });

    final db = await DatabaseHelper.instance.database;
    final apiKeys = await db.query(
        'user_api_keys',
        where: 'user_id = ? AND platform_id = ?',
        whereArgs: [widget.currentUserId, _selectedPlatformId]
    );

    if (apiKeys.isEmpty) {
      setState(() {
        _aiResponse = "Error: No API Key found for this platform. Please add it in your settings.";
        _isLoading = false;
      });
      return;
    }

    String apiKey = apiKeys.first['token_hash'] as String;
    String contextData = _formatMemosForAI();
    String question = _promptController.text;
    String endpoint = _getApiEndpoint(_selectedPlatformId!);

    try {
      final response = await http.post(
        Uri.parse(endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          "model": _selectedModel,
          "messages": [
            {
              "role": "system",
              "content": "You are a helpful assistant analyzing personal memos. Here is the context from the user's memos:\n$contextData"
            },
            {
              "role": "user",
              "content": question
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        setState(() {
          _aiResponse = data['choices'][0]['message']['content'];
        });
      } else {
        setState(() {
          _aiResponse = "Error ${response.statusCode}: ${response.body}";
        });
      }
    } catch (e) {
      setState(() {
        _aiResponse = "Failed to connect: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Talk with AI'),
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'Platform'),
                    value: _selectedPlatformId,
                    items: _platforms.map((p) => DropdownMenuItem(
                      value: p['id'] as String,
                      child: Text(p['name_display'] as String),
                    )).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedPlatformId = val);
                        _loadModels(val);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'Model'),
                    value: _selectedModel,
                    items: _models.map((m) => DropdownMenuItem(
                      value: m['model'] as String,
                      child: Text(m['model'] as String),
                    )).toList(),
                    onChanged: (val) {
                      setState(() => _selectedModel = val);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Selected Context: ${widget.selectedMemos.length} memos', style: const TextStyle(fontWeight: FontWeight.bold)),
            TextField(
              controller: _promptController,
              decoration: const InputDecoration(labelText: 'Ask AI (e.g., Summarize my notes)'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : _askAI,
              child: _isLoading ? const CircularProgressIndicator() : const Text('Ask'),
            ),
            const Divider(),

            // สร้างกล่องสำหรับใส่ข้อความตอบกลับของ AI ให้มี ScrollBar
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(_aiResponse),
                ),
              ),
            ),

            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to Dashboard'),
            )
          ],
        ),
      ),
    );
  }
}
