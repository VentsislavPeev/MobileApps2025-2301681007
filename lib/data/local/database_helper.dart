import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/data/models/sound_model.dart';

/// Data Layer — Local data source.
///
/// Singleton that owns the SQLite connection and exposes *raw* CRUD operations
/// on `Map<String, dynamic>` rows for two tables: `mixes` (saved soundscapes)
/// and `sounds` (the catalog of available sounds, seeded with built-ins but
/// extendable by the user). It has no idea what a [SoundMix] or [Sound] is —
/// the repositories map between rows and domain objects.
class DatabaseHelper {
  // Private constructor + single static instance = singleton.
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const String _databaseName = 'eco_echo.db';
  // v2: replaced the fixed rain/cafe/whiteNoise columns with a flexible
  // soundLevels JSON column and added the user-extendable `sounds` table.
  // v3: added the `isLocalFile` flag so user-picked device files are
  // distinguished from bundled assets.
  static const int _databaseVersion = 3;

  static const String mixTable = 'mixes';
  static const String soundTable = 'sounds';

  // Cached connection; opened lazily on first use.
  Database? _database;

  Future<Database> get database async {
    return _database ??= await _initDatabase();
  }

  Future<Database> _initDatabase() async {
    // `path` joins the platform's database directory with our file name.
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, _databaseName);

    return openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Runs once, the first time the database file is created.
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $soundTable (
        ${Sound.columnId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${Sound.columnName} TEXT NOT NULL,
        ${Sound.columnAssetPath} TEXT NOT NULL,
        ${Sound.columnIconName} TEXT NOT NULL,
        ${Sound.columnIsBuiltIn} INTEGER NOT NULL DEFAULT 0,
        ${Sound.columnIsLocalFile} INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE $mixTable (
        ${SoundMix.columnId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${SoundMix.columnName} TEXT NOT NULL,
        ${SoundMix.columnLevels} TEXT NOT NULL
      )
    ''');

    await _seedBuiltInSounds(db);
  }

  /// Wipe & rewrite on upgrade — the v1 schema (fixed columns) is incompatible
  /// with the flexible level map, and this is a fresh project, so any old saved
  /// mixes are discarded rather than migrated.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await db.execute('DROP TABLE IF EXISTS $mixTable');
    await db.execute('DROP TABLE IF EXISTS $soundTable');
    await _onCreate(db, newVersion);
  }

  /// The sounds shipped with the app. Built-in flag protects them from user
  /// deletion. Asset paths are relative to `assets/` (see pubspec).
  Future<void> _seedBuiltInSounds(Database db) async {
    const builtIns = [
      Sound(
        name: 'Rain',
        assetPath: 'audio/rain.mp3',
        iconName: 'water_drop',
        isBuiltIn: true,
      ),
      Sound(
        name: 'Heavy Rain',
        assetPath: 'audio/rain_heavy.mp3',
        iconName: 'thunderstorm',
        isBuiltIn: true,
      ),
      Sound(
        name: 'Cafe',
        assetPath: 'audio/cafe.mp3',
        iconName: 'local_cafe',
        isBuiltIn: true,
      ),
      Sound(
        name: 'Waves',
        assetPath: 'audio/waves.mp3',
        iconName: 'waves',
        isBuiltIn: true,
      ),
      Sound(
        name: 'Birds',
        assetPath: 'audio/birds.mp3',
        iconName: 'flutter_dash',
        isBuiltIn: true,
      ),
      Sound(
        name: 'Forest Birds',
        assetPath: 'audio/birds_2.mp3',
        iconName: 'forest',
        isBuiltIn: true,
      ),
    ];

    final batch = db.batch();
    for (final sound in builtIns) {
      batch.insert(soundTable, sound.toMap());
    }
    await batch.commit(noResult: true);
  }

  // ---- Mix CRUD ----------------------------------------------------------

  /// Inserts a mix row and returns the new auto-generated id.
  Future<int> insertMix(Map<String, dynamic> row) async {
    final db = await database;
    return db.insert(mixTable, row);
  }

  /// Returns every mix row, newest first.
  Future<List<Map<String, dynamic>>> queryAllMixes() async {
    final db = await database;
    return db.query(mixTable, orderBy: '${SoundMix.columnId} DESC');
  }

  /// Updates the mix whose id matches `row['id']`. Returns rows affected.
  Future<int> updateMix(Map<String, dynamic> row) async {
    final db = await database;
    final id = row[SoundMix.columnId] as int;
    return db.update(
      mixTable,
      row,
      where: '${SoundMix.columnId} = ?',
      whereArgs: [id],
    );
  }

  /// Deletes the mix with the given id. Returns rows affected.
  Future<int> deleteMix(int id) async {
    final db = await database;
    return db.delete(
      mixTable,
      where: '${SoundMix.columnId} = ?',
      whereArgs: [id],
    );
  }

  // ---- Sound CRUD --------------------------------------------------------

  /// Inserts a sound row and returns the new auto-generated id.
  Future<int> insertSound(Map<String, dynamic> row) async {
    final db = await database;
    return db.insert(soundTable, row);
  }

  /// Returns every sound row, oldest first (built-ins seeded first stay on top).
  Future<List<Map<String, dynamic>>> queryAllSounds() async {
    final db = await database;
    return db.query(soundTable, orderBy: '${Sound.columnId} ASC');
  }

  /// Deletes the sound with the given id. Returns rows affected.
  Future<int> deleteSound(int id) async {
    final db = await database;
    return db.delete(
      soundTable,
      where: '${Sound.columnId} = ?',
      whereArgs: [id],
    );
  }

  /// Closes the database (useful in tests).
  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
