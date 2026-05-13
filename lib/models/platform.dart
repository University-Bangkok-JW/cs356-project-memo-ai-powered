import '../database_helper.dart';

class Platform {
  final String id;
  final String nameDisplay;
  final String? createdAt;

  Platform({
    required this.id,
    required this.nameDisplay,
    this.createdAt,
  });

  factory Platform.fromMap(Map<String, dynamic> map) {
    return Platform(
      id: map['id'] as String,
      nameDisplay: map['name_display'] as String,
      createdAt: map['created_at'] as String?,
    );
  }

  // Database Operations

  static Future<List<Platform>> getAll() async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query('platforms');
    return results.map((m) => Platform.fromMap(m)).toList();
  }
}
