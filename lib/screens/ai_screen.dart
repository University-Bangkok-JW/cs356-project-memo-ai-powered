import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:ui'; // Required for ImageFilter
import '../models/memo.dart';
import '../models/deepseek_response.dart';
import '../database_helper.dart';
import '../ai_tools.dart';
import '../utils/logout.dart';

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

  String _upcomingMemosContext = '';
  List<String> _dynamicPrompts = [];
  bool _isLoadingPrompts = false;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    await _loadUpcomingMemos();
    await _loadPlatforms();
  }

  Future<void> _loadUpcomingMemos() async {
    final db = await DatabaseHelper.instance.database;
    String today = DateTime.now().toIso8601String().substring(0, 10);
    String thirtyDaysLater = DateTime.now().add(const Duration(days: 30)).toIso8601String().substring(0, 10);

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
              "content": "You are a smart assistant. The user has the following upcoming schedules for the next 30 days:\n$_upcomingMemosContext\n\nGenerate exactly 5 new, highly varied, short, distinct, and natural questions the user could ask you about these schedules. Make sure they are different from previous suggestions. Return ONLY a valid JSON array of strings, with no markdown formatting and no extra text. Example: [\"What do I have planned for next week?\", \"When is my meeting with John?\", \"Do I have any events this Friday?\", \"What is my next appointment?\", \"Show me my schedules for tomorrow.\"]"
            }
          ],
          "temperature": 0.8 // Slightly higher temperature for more randomness
        }),
      );

      if (response.statusCode == 200) {
        var data = jsonDecode(utf8.decode(response.bodyBytes));
        var dsResponse = DeepseekResponse.fromJson(data);
        
        if (dsResponse.choices.isNotEmpty) {
          String content = dsResponse.choices[0].message.content ?? '';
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
      var dsResponse = DeepseekResponse.fromJson(data);
      
      if (dsResponse.choices.isEmpty) {
        if (mounted) setState(() => _aiResponse = "No response content.");
        return;
      }

      var assistantMessageObj = dsResponse.choices[0].message;

      if (assistantMessageObj.toolCalls != null && assistantMessageObj.toolCalls!.isNotEmpty) {
        if (mounted) setState(() => _aiResponse = "Searching your records...");

        // Add the assistant's tool call request message back to the conversation
        messages.add(assistantMessageObj.toJson());

        for (var toolCall in assistantMessageObj.toolCalls!) {
          String funcName = toolCall.function.name;
          String funcArgs = toolCall.function.arguments;

          String toolResult = await AiTools.executeToolCall(widget.currentUserId, funcName, funcArgs);

          messages.add({
            "role": "tool",
            "tool_call_id": toolCall.id,
            "name": funcName,
            "content": toolResult
          });
        }

        // Send back the function results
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
          var followUpResponse = DeepseekResponse.fromJson(data);
          
          if (mounted) {
            setState(() {
              _aiResponse = followUpResponse.choices.isNotEmpty 
                  ? (followUpResponse.choices[0].message.content ?? "No content generated") 
                  : "No response content.";
            });
          }
        } else {
          if (mounted) setState(() => _aiResponse = "API Error on Tool Return: ${response.statusCode}");
        }
      } else {
        if (mounted) {
          setState(() {
            _aiResponse = assistantMessageObj.content ?? "No response content.";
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

  // Method to clear response, text field, and fetch new prompts
  void _resetChat() {
    setState(() {
      _aiResponse = '';
      _promptController.clear();
    });
    // Fetch new dynamic prompts from AI
    _fetchDynamicPrompts();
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
          title: const Text('AI Assistant'),
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => logoutUser(context),
            )
          ],
        ),
        body: SafeArea(
          child: Padding(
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
                          if (val != null) _fetchDynamicPrompts();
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
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : () => _askAI(),
                        style: ElevatedButton.styleFrom(minimumSize: const Size(0, 45)),
                        child: _isLoading
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Ask AI'),
                      ),
                    ),
                    // Show refresh button if AI response is available and not currently loading
                    if (_aiResponse.isNotEmpty && !_isLoading) ...[
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _resetChat,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(45, 45),
                          padding: EdgeInsets.zero,
                          backgroundColor: Colors.white70,
                          foregroundColor: Colors.black87,
                        ),
                        child: const Icon(Icons.refresh),
                      ),
                    ]
                  ],
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.3),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                          borderRadius: BorderRadius.circular(16),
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
                                  style: TextStyle(color: Colors.black54, fontSize: 15, fontWeight: FontWeight.w500),
                                ),
                                if (_isLoadingPrompts)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 16.0),
                                    child: Row(
                                      children: [
                                        SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                        SizedBox(width: 10),
                                        Text("AI is generating example prompts...", style: TextStyle(color: Colors.black54)),
                                      ],
                                    ),
                                  ),
                                if (!_isLoadingPrompts && _dynamicPrompts.isNotEmpty) ...[
                                  const SizedBox(height: 20),
                                  const Text(
                                    "Or try asking about your schedules:",
                                    style: TextStyle(color: Colors.black87, fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8.0,
                                    runSpacing: 8.0,
                                    children: _dynamicPrompts.map((prompt) {
                                      return ActionChip(
                                        label: Text(prompt, style: const TextStyle(fontSize: 13)),
                                        backgroundColor: Colors.white.withValues(alpha: 0.5),
                                        side: BorderSide(color: Colors.white.withValues(alpha: 0.8)),
                                        onPressed: () => _askAI(predefinedPrompt: prompt),
                                      );
                                    }).toList(),
                                  ),
                                ]
                              ],
                            )
                                : SelectableText(
                              _aiResponse,
                              style: const TextStyle(fontSize: 15, height: 1.4, color: Colors.black87),
                            ),
                          ),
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
        ),
      ),
    );
  }
}
