import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  /// Private constructor to enforce the singleton pattern for the database helper.
  DatabaseHelper._init();

  /// Gets the singleton database instance, initializing it if it hasn't been already.
  Future<Database> get database async {
    if (_database != null) return _database!;
    // Increased version to 3 to trigger onUpgrade for location_target
    _database = await _initDB('app_database.db');
    return _database!;
  }

  /// Initializes the SQLite database at the specified file path and handles opening it.
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 3, onCreate: _createDB, onUpgrade: _upgradeDB);
  }

  /// Handles database schema upgrades
  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE memos ADD COLUMN tag TEXT');
      await db.execute('ALTER TABLE memos ADD COLUMN location TEXT');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE memos ADD COLUMN location_target TEXT');
    }
  }

  /// Creates the initial database tables and inserts the default configuration data.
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
        date_target TEXT,
        tag TEXT,
        location TEXT,
        location_target TEXT,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE platforms (
        id VARCHAR(100) PRIMARY KEY,
        name_display VARCHAR(255) NOT NULL,
        created_at TEXT
      )
    ''');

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

    String now = DateTime.now().toIso8601String();
    await db.insert('platforms', {'id': 'deepseek', 'name_display': 'DeepSeek', 'created_at': now});
    await db.insert('platforms', {'id': 'openai', 'name_display': 'OpenAI', 'created_at': now});
    await db.insert('platforms', {'id': 'openrouter', 'name_display': 'OpenRouter', 'created_at': now});

    await db.insert('models', {'platform_id': 'deepseek', 'model': 'deepseek-chat', 'is_available': 1, 'created_at': now});
    await db.insert('models', {'platform_id': 'openai', 'model': 'gpt-3.5-turbo', 'is_available': 1, 'created_at': now});
    await db.insert('models', {'platform_id': 'openrouter', 'model': 'openrouter/auto', 'is_available': 1, 'created_at': now});
  }
}
