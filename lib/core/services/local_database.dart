import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite storage. Everything stays on the device; nothing is synced.
class LocalDatabase {
  static const version = 1;
  final Database db;
  LocalDatabase(this.db);

  static Future<LocalDatabase> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'english_buddy.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(version: version, onCreate: (db, v) => createSchema(db)),
    );
    return LocalDatabase(db);
  }

  static Future<void> createSchema(Database db) async {
    final batch = db.batch();
    batch.execute('CREATE TABLE kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
    batch.execute('''CREATE TABLE activity (
      id INTEGER PRIMARY KEY AUTOINCREMENT, module TEXT NOT NULL, item_id TEXT NOT NULL,
      correct INTEGER NOT NULL, score REAL NOT NULL, seconds INTEGER NOT NULL, ts INTEGER NOT NULL)''');
    batch.execute('CREATE INDEX idx_activity_ts ON activity(ts)');
    batch.execute('''CREATE TABLE word_srs (
      word_id TEXT PRIMARY KEY, box INTEGER NOT NULL, due INTEGER NOT NULL,
      correct INTEGER NOT NULL, wrong INTEGER NOT NULL, last INTEGER NOT NULL)''');
    batch.execute('CREATE TABLE stars (award_key TEXT PRIMARY KEY, amount INTEGER NOT NULL, reason TEXT NOT NULL, ts INTEGER NOT NULL)');
    batch.execute('CREATE TABLE badges (id TEXT PRIMARY KEY, ts INTEGER NOT NULL)');
    batch.execute('CREATE TABLE stickers (id TEXT PRIMARY KEY, ts INTEGER NOT NULL)');
    batch.execute('CREATE TABLE favorites (word_id TEXT PRIMARY KEY, ts INTEGER NOT NULL)');
    batch.execute('''CREATE TABLE mistakes (
      id INTEGER PRIMARY KEY AUTOINCREMENT, module TEXT NOT NULL, item_id TEXT NOT NULL,
      prompt TEXT NOT NULL, given TEXT NOT NULL, expected TEXT NOT NULL, ts INTEGER NOT NULL)''');
    batch.execute('CREATE TABLE ai_usage (day TEXT PRIMARY KEY, count INTEGER NOT NULL)');
    batch.execute('CREATE TABLE lesson_state (key TEXT PRIMARY KEY, json TEXT NOT NULL, ts INTEGER NOT NULL)');
    await batch.commit(noResult: true);
  }

  Future<String?> getKv(String key) async {
    final r = await db.query('kv', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  Future<void> setKv(String key, String value) =>
      db.insert('kv', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Deletes all learning data. Settings are kept unless [includeSettings].
  Future<void> wipe({bool includeSettings = false}) async {
    final batch = db.batch();
    for (final t in ['activity', 'word_srs', 'stars', 'badges', 'stickers', 'favorites', 'mistakes', 'ai_usage', 'lesson_state']) {
      batch.delete(t);
    }
    if (includeSettings) batch.delete('kv');
    await batch.commit(noResult: true);
  }
}
