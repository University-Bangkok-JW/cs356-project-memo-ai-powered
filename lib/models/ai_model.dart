import '../database_helper.dart';

class AiModel {
  final int? id;
  final String platformId;
  final String model;
  final int isAvailable;
  final String? createdAt;
  final String? updatedAt;

  AiModel({
    this.id,
    required this.platformId,
    required this.model,
    required this.isAvailable,
    this.createdAt,
    this.updatedAt,
  });

  factory AiModel.fromMap(Map<String, dynamic> map) {
    return AiModel(
      id: map['id'] as int?,
      platformId: map['platform_id'] as String,
      model: map['model'] as String,
      isAvailable: map['is_available'] as int,
      createdAt: map['created_at'] as String?,
      updatedAt: map['updated_at'] as String?,
    );
  }

  // Database Operations

  static Future<List<AiModel>> getByPlatform(String platformId) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'models',
      where: 'platform_id = ? AND is_available = 1',
      whereArgs: [platformId],
    );
    return results.map((m) => AiModel.fromMap(m)).toList();
  }
}
