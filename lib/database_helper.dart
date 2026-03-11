import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  /// Lazily opens the shared database instance for the app.
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('app_database.db');
    return _database!;
  }

  /// Opens the database file at [filePath], creating it if needed.
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  /// Sets up all tables and seed data when the database is first created.
  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
        name_display VARCHAR(100) NOT NULL,
        pwd_hash TEXT NOT NULL,
        email TEXT NOT NULL,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE memos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        contents TEXT NOT NULL,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users (id)
      )
    ''');

    // Platforms table
    await db.execute('''
      CREATE TABLE platforms (
        id VARCHAR(100) PRIMARY KEY,
        name_display VARCHAR(255) NOT NULL,
        created_at TEXT
      )
    ''');

    // Models table
    await db.execute('''
      CREATE TABLE models (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        platform_id VARCHAR(100) NOT NULL,
        model VARCHAR(100) NOT NULL,
        is_available INTEGER,
        created_at TEXT,
        updated_at TEXT,
        FOREIGN KEY (platform_id) REFERENCES platforms (id)
      )
    ''');

    // User API keys table
    await db.execute('''
      CREATE TABLE user_api_keys (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        platform_id VARCHAR(100) NOT NULL,
        token_hash TEXT NOT NULL,
        created_at TEXT,
        updated_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users (id),
        FOREIGN KEY (platform_id) REFERENCES platforms (id)
      )
    ''');

    // --- Insert default data for testing ---
    String now = DateTime.now().toIso8601String();
    await db.insert('platforms', {'id': 'deepseek', 'name_display': 'DeepSeek', 'created_at': now});
    await db.insert('platforms', {'id': 'openai', 'name_display': 'OpenAI', 'created_at': now});
    await db.insert('platforms', {'id': 'openrouter', 'name_display': 'OpenRouter', 'created_at': now});

    await db.insert('models', {'platform_id': 'deepseek', 'model': 'deepseek-chat', 'is_available': 1, 'created_at': now});
    await db.insert('models', {'platform_id': 'openai', 'model': 'gpt-3.5-turbo', 'is_available': 1, 'created_at': now});
    await db.insert('models', {'platform_id': 'openrouter', 'model': 'openrouter/auto', 'is_available': 1, 'created_at': now});
  }
}
