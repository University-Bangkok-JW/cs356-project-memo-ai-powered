import '../database_helper.dart';

class UserApiKey {
  final int? id;
  final int userId;
  final String platformId;
  final String tokenHash;
  final String? createdAt;
  final String? updatedAt;

  UserApiKey({
    this.id,
    required this.userId,
    required this.platformId,
    required this.tokenHash,
    this.createdAt,
    this.updatedAt,
  });

  factory UserApiKey.fromMap(Map<String, dynamic> map) {
    return UserApiKey(
      id: map['id'] as int?,
      userId: map['user_id'] as int,
      platformId: map['platform_id'] as String,
      tokenHash: map['token_hash'] as String,
      createdAt: map['created_at'] as String?,
      updatedAt: map['updated_at'] as String?,
    );
  }

  // Database Operations

  static Future<UserApiKey?> getByPlatform(int userId, String platformId) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'user_api_keys',
      where: 'user_id = ? AND platform_id = ?',
      whereArgs: [userId, platformId],
    );
    if (results.isNotEmpty) return UserApiKey.fromMap(results.first);
    return null;
  }

  static Future<List<UserApiKey>> getAllForUser(int userId) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'user_api_keys',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return results.map((m) => UserApiKey.fromMap(m)).toList();
  }

  static Future<void> save(int userId, String platformId, String tokenHash) async {
    final db = await DatabaseHelper.instance.database;
    final existing = await getByPlatform(userId, platformId);
    String now = DateTime.now().toIso8601String();

    if (existing == null) {
      await db.insert('user_api_keys', {
        'user_id': userId,
        'platform_id': platformId,
        'token_hash': tokenHash,
        'created_at': now,
      });
    } else {
      await db.update(
        'user_api_keys',
        {
          'token_hash': tokenHash,
          'updated_at': now,
        },
        where: 'user_id = ? AND platform_id = ?',
        whereArgs: [userId, platformId],
      );
    }
  }
}
