import '../database_helper.dart';

class UserModel {
  final int? id;
  final String nameDisplay;
  final String pwdHash;
  final String email;
  final String? createdAt;
  final String? updatedAt;

  UserModel({
    this.id,
    required this.nameDisplay,
    required this.pwdHash,
    required this.email,
    this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name_display': nameDisplay,
      'pwd_hash': pwdHash,
      'email': email,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      nameDisplay: map['name_display'] as String,
      pwdHash: map['pwd_hash'] as String,
      email: map['email'] as String,
      createdAt: map['created_at'] as String?,
      updatedAt: map['updated_at'] as String?,
    );
  }

  // Database Operations

  static Future<UserModel?> findByEmail(String email) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query('users', where: 'email = ?', whereArgs: [email.toLowerCase()]);
    if (results.isNotEmpty) return UserModel.fromMap(results.first);
    return null;
  }

  static Future<UserModel?> findById(int id) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (results.isNotEmpty) return UserModel.fromMap(results.first);
    return null;
  }

  static Future<UserModel?> loginLocal(String loginId, String hashedPwd) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'users',
      where: '(email = ? OR name_display = ?) AND pwd_hash = ?',
      whereArgs: [loginId.toLowerCase(), loginId.toLowerCase(), hashedPwd],
    );
    if (results.isNotEmpty) return UserModel.fromMap(results.first);
    return null;
  }

  static Future<bool> checkNameExists(String name) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query('users', where: 'name_display = ?', whereArgs: [name.toLowerCase()]);
    return results.isNotEmpty;
  }

  static Future<bool> checkDuplicateForUpdate(String email, String name, int excludeId) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.query(
      'users',
      where: '(email = ? OR name_display = ?) AND id != ?',
      whereArgs: [email.toLowerCase(), name.toLowerCase(), excludeId],
    );
    return results.isNotEmpty;
  }

  static Future<int> insert(UserModel user) async {
    final db = await DatabaseHelper.instance.database;
    return await db.insert('users', user.toMap());
  }

  static Future<int> updateInfo(int id, String nameDisplay, String email, String updatedAt) async {
    final db = await DatabaseHelper.instance.database;
    return await db.update(
      'users',
      {
        'name_display': nameDisplay,
        'email': email,
        'updated_at': updatedAt,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
