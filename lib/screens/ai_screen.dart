import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/memo.dart';
import '../database_helper.dart';
import '../ai_tools.dart';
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

    // Ensure widget is still mounted before setting state
    if (!mounted) return;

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

    if (!mounted) return;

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
      if (mounted) {
        setState(() {
          _aiResponse = "Error: No API Key found for this platform. Please set it in Settings.";
          _isLoading = false;
        });
      }
      return;
    }

    String apiKey = apiKeys.first['token_hash'] as String;
    String today = DateTime.now().toIso8601String().substring(0, 10);
    String question = _promptController.text;
    String endpoint = _getApiEndpoint(_selectedPlatformId!);

    List<Map<String, dynamic>> messages = [
      {
        "role": "system",
        "content": """You are a smart personal assistant. Today's date is $today. 
         Use the appropriate tools to fetch the user's data:
        1. Use 'get_user_schedule' for future plans, appointments, or event dates.
        2. Use 'get_written_memos' for asking what was written/noted down on a specific date in the past.
        3. Use 'get_memos_for_dates' when the user references several exact days in a single request (e.g., 'What did I write on January 1st and 2nd?').
        4. Use 'get_all_memos' only if they ask for their entire history.
        Answer based ONLY on the tool's results."""
      },
      {
        "role": "user",
        "content": question
      }
    ];

    try {
      var response = await http.post(
        Uri.parse(endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          "model": _selectedModel,
          "messages": messages,
          "tools": AiTools.availableTools,
          "tool_choice": "auto"
        }),
      );

      if (response.statusCode != 200) {
        if (mounted) setState(() => _aiResponse = "API Error ${response.statusCode}: ${response.body}");
        return;
      }

      var data = jsonDecode(utf8.decode(response.bodyBytes));
      // Fix: Cast to Map<String, dynamic> to match messages list type.
      Map<String, dynamic> assistantMessage = data['choices'][0]['message'] as Map<String, dynamic>;

      if (assistantMessage['tool_calls'] != null) {
        if (mounted) setState(() => _aiResponse = "Searching your records...");

        messages.add(assistantMessage);

        for (var toolCall in assistantMessage['tool_calls']) {
          String funcName = toolCall['function']['name'] as String;
          // Fix: Prevent null values from crashing the execution.
          String funcArgs = toolCall['function']['arguments'] ?? '{}';

          String toolResult = await AiTools.executeToolCall(widget.currentUserId, funcName, funcArgs);

          messages.add({
            "role": "tool",
            "tool_call_id": toolCall['id'],
            "name": funcName,
            "content": toolResult
          });
        }

        // Second API call resolving the tool's response.
        response = await http.post(
          Uri.parse(endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({
            "model": _selectedModel,
            "messages": messages,
            // Include tools again to satisfy constraints of some LLM providers.
            "tools": AiTools.availableTools,
          }),
        );

        if (response.statusCode == 200) {
          data = jsonDecode(utf8.decode(response.bodyBytes));
          if (mounted) {
            setState(() {
              _aiResponse = data['choices'][0]['message']['content'];
            });
          }
        } else {
          if (mounted) setState(() => _aiResponse = "API Error on Tool Return: ${response.statusCode}");
        }
      } else {
        if (mounted) {
          setState(() {
            _aiResponse = assistantMessage['content'] ?? "No response content.";
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _aiResponse = "Connection Failed: $e";
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _promptController.clear();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Assistant'),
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
                    initialValue: _selectedPlatformId,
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
                    initialValue: _selectedModel,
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
            const SizedBox(height: 15),
            TextField(
              controller: _promptController,
              decoration: const InputDecoration(
                labelText: 'Your prompt',
                hintText: 'e.g., What did I write today?',
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _isLoading ? null : _askAI,
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 45)),
              child: _isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Ask AI'),
            ),
            const Divider(height: 30),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blueGrey[50],
                  border: Border.all(color: Colors.blueGrey.shade200),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Scrollbar(
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    child: SelectableText(
                      _aiResponse.isEmpty ? "AI response will appear here..." : _aiResponse,
                      style: const TextStyle(fontSize: 15, height: 1.4),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Return to Dashboard'),
            )
          ],
        ),
      ),
    );
  }
}
