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

  // Stores the pre-loaded memos for the next 30 days
  String _upcomingMemosContext = '';

  // Variables for AI-generated dynamic example prompts
  List<String> _dynamicPrompts = [];
  bool _isLoadingPrompts = false;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  // Load memos first, then load platforms and models so we have context ready for the AI prompt generator
  Future<void> _initializeData() async {
    await _loadUpcomingMemos();
    await _loadPlatforms();
  }

  Future<void> _loadUpcomingMemos() async {
    final db = await DatabaseHelper.instance.database;
    String today = DateTime.now().toIso8601String().substring(0, 10);
    String thirtyDaysLater = DateTime.now().add(const Duration(days: 30)).toIso8601String().substring(0, 10);

    // Fetch only records that have a target date within the next 30 days
    final results = await db.query(
      'memos',
      where: 'user_id = ? AND date_target IS NOT NULL AND date_target BETWEEN ? AND ?',
      whereArgs: [widget.currentUserId, today, thirtyDaysLater],
      orderBy: 'date_target ASC',
    );

    if (results.isNotEmpty) {
      StringBuffer buffer = StringBuffer();
      for (var row in results) {
        buffer.writeln("[Target Date: ${row['date_target']}] Schedule: ${row['contents']}");
      }
      _upcomingMemosContext = buffer.toString();
    } else {
      _upcomingMemosContext = "No upcoming schedules found for the next 30 days.";
    }
  }

  Future<void> _loadPlatforms() async {
    final db = await DatabaseHelper.instance.database;
    final platforms = await db.query('platforms');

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
        // After models are loaded and selected, generate dynamic prompts
        _fetchDynamicPrompts();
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

  // Uses AI to generate clickable example prompts based on the user's data
  Future<void> _fetchDynamicPrompts() async {
    if (_selectedPlatformId == null || _selectedModel == null) return;

    setState(() {
      _isLoadingPrompts = true;
      _dynamicPrompts = [];
    });

    try {
      final db = await DatabaseHelper.instance.database;
      final apiKeys = await db.query(
          'user_api_keys',
          where: 'user_id = ? AND platform_id = ?',
          whereArgs: [widget.currentUserId, _selectedPlatformId]
      );

      if (apiKeys.isEmpty) {
        if (mounted) setState(() => _isLoadingPrompts = false);
        return;
      }

      String apiKey = apiKeys.first['token_hash'] as String;
      String endpoint = _getApiEndpoint(_selectedPlatformId!);

      var response = await http.post(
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
              "content": "You are a smart assistant. The user has the following upcoming schedules for the next 30 days:\n$_upcomingMemosContext\n\nGenerate exactly 3 short, distinct, and natural questions the user could ask you about these schedules. Return ONLY a valid JSON array of strings, with no markdown formatting and no extra text. Example: [\"What do I have planned for next week?\", \"When is my meeting with John?\", \"Do I have any events this Friday?\"]"
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        var data = jsonDecode(utf8.decode(response.bodyBytes));
        String content = data['choices'][0]['message']['content'];

        // Clean up markdown block if the AI accidentally adds it
        content = content.replaceAll(RegExp(r'```json|```'), '').trim();

        try {
          List<dynamic> parsed = jsonDecode(content);
          if (mounted) {
            setState(() {
              _dynamicPrompts = parsed.map((e) => e.toString()).toList();
            });
          }
        } catch (e) {
          debugPrint("JSON parsing failed for AI prompts: $e");
        }
      }
    } catch (e) {
      debugPrint("Failed to fetch dynamic prompts: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingPrompts = false;
        });
      }
    }
  }

  Future<void> _askAI({String? predefinedPrompt}) async {
    String question = predefinedPrompt ?? _promptController.text;

    if (question.trim().isEmpty || _selectedPlatformId == null || _selectedModel == null) return;

    if (predefinedPrompt != null) {
      _promptController.text = predefinedPrompt;
    }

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
    String endpoint = _getApiEndpoint(_selectedPlatformId!);

    List<Map<String, dynamic>> messages = [
      {
        "role": "system",
        "content": """You are a smart personal assistant. Today's date is $today. 
         Use the appropriate tools to fetch the user's data if needed:
        1. Use 'get_user_schedule' for future plans, appointments, or event dates.
        2. Use 'get_written_memos' for asking what was written/noted down on a specific date in the past.
        3. Use 'get_memos_for_dates' when the user references several exact days in a single request.
        4. Use 'get_all_memos' only if they ask for their entire history.
        Answer based ONLY on the tool's results and the pre-loaded context below.
        
        [PRE-LOADED CONTEXT: USER'S UPCOMING SCHEDULES FOR THE NEXT 30 DAYS]
        $_upcomingMemosContext
        """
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
      Map<String, dynamic> assistantMessage = data['choices'][0]['message'] as Map<String, dynamic>;

      if (assistantMessage['tool_calls'] != null) {
        if (mounted) setState(() => _aiResponse = "Searching your records...");

        messages.add(assistantMessage);

        for (var toolCall in assistantMessage['tool_calls']) {
          String funcName = toolCall['function']['name'] as String;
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
                      setState(() {
                        _selectedModel = val;
                      });
                      if (val != null) _fetchDynamicPrompts(); // Refresh prompts for new model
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
              onPressed: _isLoading ? null : () => _askAI(),
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 45)),
              child: _isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Ask AI'),
            ),
            const Divider(height: 30),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blueGrey[50],
                  border: Border.all(color: Colors.blueGrey.shade200),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Scrollbar(
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    child: _aiResponse.isEmpty
                        ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "AI response will appear here...",
                          style: TextStyle(color: Colors.blueGrey, fontSize: 15, fontWeight: FontWeight.w500),
                        ),
                        if (_isLoadingPrompts)
                          const Padding(
                            padding: EdgeInsets.only(top: 16.0),
                            child: Row(
                              children: [
                                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                SizedBox(width: 10),
                                Text("AI is generating example prompts...", style: TextStyle(color: Colors.grey)),
                              ],
                            ),
                          ),
                        if (!_isLoadingPrompts && _dynamicPrompts.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text(
                            "Or try asking about your schedules:",
                            style: TextStyle(color: Colors.blueGrey, fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8.0,
                            runSpacing: 8.0,
                            children: _dynamicPrompts.map((prompt) {
                              return ActionChip(
                                label: Text(prompt, style: const TextStyle(fontSize: 13)),
                                backgroundColor: Colors.white,
                                side: BorderSide(color: Colors.blueGrey.shade200),
                                onPressed: () => _askAI(predefinedPrompt: prompt),
                              );
                            }).toList(),
                          ),
                        ]
                      ],
                    )
                        : SelectableText(
                      _aiResponse,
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
