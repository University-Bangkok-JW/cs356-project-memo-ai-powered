import '../database_helper.dart';

class Memo {
  final int? id;
  final int userId;
  final String contents;
  final String? dateTarget; // Target date for the memo or schedule
  final String? tag;
  final String? location; // Saved location (GPS)
  final String? locationTarget; // Booking/Target location
  final String? createdAt;

  Memo({
    this.id,
    required this.userId,
    required this.contents,
    this.dateTarget,
    this.tag,
    this.location,
    this.locationTarget,
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'contents': contents,
      'date_target': dateTarget,
      'tag': tag,
      'location': location,
      'location_target': locationTarget,
      'created_at': createdAt,
    };
  }

  factory Memo.fromMap(Map<String, dynamic> map) {
    return Memo(
      id: map['id'] as int?,
      userId: map['user_id'] as int,
      contents: map['contents'] as String,
      dateTarget: map['date_target'] as String?,
      tag: map['tag'] as String?,
      location: map['location'] as String?,
      locationTarget: map['location_target'] as String?,
      createdAt: map['created_at'] as String?,
    );
  }

  // Database Operations

  static Future<int> insert(Memo memo) async {
    final db = await DatabaseHelper.instance.database;
    return await db.insert('memos', memo.toMap());
  }

  static Future<int> update(int id, String contents, String? dateTarget, String? tag, String? location, String? locationTarget) async {
    final db = await DatabaseHelper.instance.database;
    return await db.update(
      'memos',
      {
        'contents': contents,
        'date_target': dateTarget,
        'tag': tag,
        'location': location,
        'location_target': locationTarget,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<List<Memo>> getDashboardMemos(int userId, int limit, int offset) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'memos',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );
    return results.map((m) => Memo.fromMap(m)).toList();
  }

  static Future<List<Memo>> getUpcomingMemos(int userId, String start, String end) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'memos',
      where: 'user_id = ? AND date_target IS NOT NULL AND date_target BETWEEN ? AND ?',
      whereArgs: [userId, start, end],
      orderBy: 'date_target ASC',
    );
    return results.map((m) => Memo.fromMap(m)).toList();
  }

  // AI Tools Queries
  static Future<List<Memo>> getUserSchedule(int userId, String startDate, String endDate) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'memos',
      where: 'user_id = ? AND date_target BETWEEN ? AND ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'date_target ASC',
    );
    return results.map((m) => Memo.fromMap(m)).toList();
  }

  static Future<List<Memo>> getWrittenMemos(int userId, String startDate, String endDate) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'memos',
      where: 'user_id = ? AND substr(created_at, 1, 10) BETWEEN ? AND ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'created_at ASC',
    );
    return results.map((m) => Memo.fromMap(m)).toList();
  }

  static Future<List<Memo>> getAllMemos(int userId) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'memos',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: 100,
    );
    return results.map((m) => Memo.fromMap(m)).toList();
  }

  static Future<List<Memo>> getMemosForDates(int userId, List<String> dates) async {
    if (dates.isEmpty) return [];
    final db = await DatabaseHelper.instance.database;
    final placeholders = List.filled(dates.length, '?').join(', ');
    final results = await db.query(
      'memos',
      where: 'user_id = ? AND substr(created_at, 1, 10) IN ($placeholders)',
      whereArgs: [userId, ...dates],
      orderBy: 'created_at ASC',
    );
    return results.map((m) => Memo.fromMap(m)).toList();
  }
}
