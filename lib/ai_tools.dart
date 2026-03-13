import 'dart:convert';
import 'database_helper.dart';

class AiTools {
  // 1. Define the structure of the three tools so the AI can recognize them
  static final List<Map<String, dynamic>> availableTools = [
    {
      "type": "function",
      "function": {
        "name": "get_user_schedule",
        "description": "Fetches the user's planned memos and schedules based on the target event date. Use this when the user asks about future plans, appointments, or schedules (e.g., 'What is my schedule next month?').",
        "parameters": {
          "type": "object",
          "properties": {
            "start_date": {"type": "string", "description": "The start date, in YYYY-MM-DD format."},
            "end_date": {"type": "string", "description": "The end date, in YYYY-MM-DD format."}
          },
          "required": ["start_date", "end_date"]
        }
      }
    },
    {
      "type": "function",
      "function": {
        "name": "get_written_memos",
        "description": "Fetches memos based on the date they were written or created. Use this when the user asks 'What did I write on [date]?' or 'What memos did I note down last month?'.",
        "parameters": {
          "type": "object",
          "properties": {
            "start_date": {"type": "string", "description": "The start date, in YYYY-MM-DD format."},
            "end_date": {"type": "string", "description": "The end date, in YYYY-MM-DD format."}
          },
          "required": ["start_date", "end_date"]
        }
      }
    },
    {
      "type": "function",
      "function": {
        "name": "get_memos_for_dates",
        "description": "Fetches memos written on the exact dates provided. Use this for questions that mention multiple specific days in a single request.",
        "parameters": {
          "type": "object",
          "properties": {
            "dates": {
              "type": "array",
              "items": {"type": "string", "description": "A date in YYYY-MM-DD format."},
              "description": "The set of exact dates to fetch memos for."
            }
          },
          "required": ["dates"]
        }
      }
    },
    {
      "type": "function",
      "function": {
        "name": "get_all_memos",
        "description": "Fetches ALL memos and schedules the user has ever written. Use this ONLY when the user explicitly asks for 'all my memos' or 'everything I wrote'.",
        "parameters": {
          "type": "object",
          "properties": {},
          "required": []
        }
      }
    }
  ];

  // 2. Dispatcher routes AI-selected tool calls to the matching implementation
  static Future<String> executeToolCall(int userId, String functionName, String argumentsJson) async {
    try {
      final Map<String, dynamic> args = argumentsJson.isNotEmpty ? jsonDecode(argumentsJson) : {};

      if (functionName == 'get_user_schedule') {
        return await _getUserSchedule(userId: userId, startDate: args['start_date'] ?? '', endDate: args['end_date'] ?? '');
      } else if (functionName == 'get_written_memos') {
        return await _getWrittenMemos(userId: userId, startDate: args['start_date'] ?? '', endDate: args['end_date'] ?? '');
      } else if (functionName == 'get_memos_for_dates') {
        final List<dynamic> dates = args['dates'] ?? [];
        return await _getMemosForDates(userId: userId, dates: dates.cast<String>());
      } else if (functionName == 'get_all_memos') {
        return await _getAllMemos(userId: userId);
      }

      return jsonEncode({"error": "Unknown function $functionName"});

    } catch (e) {
      return jsonEncode({"error": "Failed to execute function: $e"});
    }
  }

  // 3.1: Retrieve memos based on the targeted event date (Target Date)
  static Future<String> _getUserSchedule({required int userId, required String startDate, required String endDate}) async {
    final db = await DatabaseHelper.instance.database;
    final List<Map<String, dynamic>> results = await db.query(
      'memos',
      where: 'user_id = ? AND date_target BETWEEN ? AND ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'date_target ASC',
    );

    if (results.isEmpty) return "empty (No schedules found)";

    StringBuffer buffer = StringBuffer();
    for (var row in results) {
      buffer.writeln("[Target Date: ${row['date_target']}] Schedule: ${row['contents']}");
    }
    return buffer.toString();
  }

  // 3.2: Retrieve memos filtered by the date they were written (Created At)
  static Future<String> _getWrittenMemos({required int userId, required String startDate, required String endDate}) async {
    final db = await DatabaseHelper.instance.database;
    // Use substr(created_at, 1, 10) to compare only the YYYY-MM-DD portion
    final List<Map<String, dynamic>> results = await db.query(
      'memos',
      where: 'user_id = ? AND substr(created_at, 1, 10) BETWEEN ? AND ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'created_at ASC',
    );

    if (results.isEmpty) return "empty (No memos written on this date)";

    StringBuffer buffer = StringBuffer();
    for (var row in results) {
      String createdDate = (row['created_at'] as String).substring(0, 10);
      buffer.writeln("[Written On: $createdDate] Memo: ${row['contents']}");
    }
    return buffer.toString();
  }

  // 3.3: Retrieve the user's entire memo history
  static Future<String> _getAllMemos({required int userId}) async {
    final db = await DatabaseHelper.instance.database;
    final List<Map<String, dynamic>> results = await db.query(
      'memos',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC', // sort from newest to oldest
      limit: 100, // cap at 100 entries to avoid token limits
    );

    if (results.isEmpty) return "empty (The database has no memos)";

    StringBuffer buffer = StringBuffer();
    for (var row in results) {
      String createdDate = (row['created_at'] as String).substring(0, 10);
      String targetDate = row['date_target'] ?? 'None';
      buffer.writeln("[Written: $createdDate | Target: $targetDate] ${row['contents']}");
    }
    return buffer.toString();
  }

  static Future<String> _getMemosForDates({required int userId, required List<String> dates}) async {
    if (dates.isEmpty) return "empty (No dates provided)";
    final db = await DatabaseHelper.instance.database;
    final placeholders = List.filled(dates.length, '?').join(', ');
    final List<Map<String, dynamic>> results = await db.query(
      'memos',
      where: 'user_id = ? AND substr(created_at, 1, 10) IN ($placeholders)',
      whereArgs: [userId, ...dates],
      orderBy: 'created_at ASC',
    );

    if (results.isEmpty) return "empty (No memos found for the requested dates)";

    StringBuffer buffer = StringBuffer();
    for (var row in results) {
      String createdDate = (row['created_at'] as String).substring(0, 10);
      buffer.writeln("[Written On: $createdDate] Memo: ${row['contents']}");
    }
    return buffer.toString();
  }
}
