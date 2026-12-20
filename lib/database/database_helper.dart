import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  // ==========================================
  // SINGLETON
  // ==========================================

  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

  DatabaseHelper._init();

  static const int _databaseVersion = 14;
  static const String _databaseName = 'zing_music_v2.db';

  /// Current on-disk schema version, used to validate portable backups.
  static int get schemaVersion => _databaseVersion;

  /// Database filename used by the backup/restore service.
  static String get databaseFileName => _databaseName;

  // ==========================================
  // DATABASE INITIALIZATION
  // ==========================================

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }

    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    try {
      final directory = await getApplicationDocumentsDirectory();

      final dbPath = join(
        directory.path,
        _databaseName,
      );

      print('DATABASE PATH: $dbPath');

      final db = await openDatabase(
        dbPath,
        version: _databaseVersion,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
        onOpen: _onOpen,
      );

      print('DATABASE OPENED SUCCESSFULLY');

      return db;
    } catch (e) {
      print('DATABASE INITIALIZATION ERROR: $e');
      rethrow;
    }
  }

  // ==========================================
  // CREATE DATABASE
  // ==========================================

  Future<void> _createDB(Database db, int version) async {
    await _createSongsTable(db);
    await _createProfileTable(db);
    await _createUsersTable(db);
    await _createMusicTracksTable(db);
    await _createListeningHistoryTable(db);
    await _createLikedSongsTable(db);
    await _createSongLyricsTable(db);
    await _createPlaylistsTables(db);
    await _ensureProfileIdentitySchema(db);
    await _ensureProfileSecurityColumns(db);
    await _ensureSongProfileColumn(db);
    await _ensureListeningHistoryProfileColumn(db);
    await _ensurePlaybackPreferencesTable(db);

    print('DATABASE TABLES CREATED');
  }

  // ==========================================
  // DATABASE UPGRADE
  // ==========================================

  Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    await _createSongsTable(db);
    await _createProfileTable(db);
    await _createUsersTable(db);
    await _createMusicTracksTable(db);
    await _createListeningHistoryTable(db);
    await _createLikedSongsTable(db);
    await _createSongLyricsTable(db);
    await _createPlaylistsTables(db);
    await _ensureProfileIdentitySchema(db);
    await _ensureProfileSecurityColumns(db);
    await _ensureSongProfileColumn(db);
    await _ensureListeningHistoryProfileColumn(db);
    await _ensurePlaybackPreferencesTable(db);

    // Ensure photo_path exists in old databases.
    await _ensurePhotoPathColumn(db);
    await _ensureThemeModeColumn(db);

    print('DATABASE UPGRADED: $oldVersion -> $newVersion');
  }

  // ==========================================
  // DATABASE OPEN
  // ==========================================

  Future<void> _onOpen(Database db) async {
    await _createSongsTable(db);
    await _createProfileTable(db);
    await _createUsersTable(db);
    await _createMusicTracksTable(db);
    await _createListeningHistoryTable(db);
    await _createLikedSongsTable(db);
    await _createSongLyricsTable(db);
    await _createPlaylistsTables(db);
    await _ensureProfileIdentitySchema(db);
    await _ensureProfileSecurityColumns(db);
    await _ensureSongProfileColumn(db);
    await _ensureListeningHistoryProfileColumn(db);
    await _ensurePlaybackPreferencesTable(db);

    // Check database structure every time it opens.
    await _ensurePhotoPathColumn(db);
    await _ensureThemeModeColumn(db);

    // Create default profile if it does not exist.
    await _insertDefaultProfile(db);

    print('DATABASE TABLES VERIFIED');
  }

  // ==========================================
  // SONGS TABLE
  // ==========================================

  Future<void> _createSongsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS songs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT,
        artist TEXT,
        album TEXT,
        duration TEXT,
        story TEXT,
        profile_id INTEGER NOT NULL DEFAULT 1
      )
    ''');

    print('SONGS TABLE READY');
  }

  // ==========================================
  // USER PROFILE TABLE
  // ==========================================

  Future<void> _createProfileTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_profile (
        id INTEGER PRIMARY KEY,
        display_name TEXT,
        username TEXT,
        bio TEXT,
        accent_color TEXT,
        theme_mode TEXT DEFAULT 'dark'
      )
    ''');

    // Add photo_path if it is missing.
    await _ensurePhotoPathColumn(db);
    await _ensureThemeModeColumn(db);

    // Insert default profile.
    await _insertDefaultProfile(db);

    print('USER PROFILE TABLE READY');
  }

  // ==========================================
  // CHECK AND ADD PHOTO_PATH COLUMN
  // ==========================================

  Future<void> _ensurePhotoPathColumn(Database db) async {
    final columns = await db.rawQuery(
      'PRAGMA table_info(user_profile)',
    );

    final hasPhotoPath = columns.any(
      (column) => column['name'] == 'photo_path',
    );

    if (!hasPhotoPath) {
      await db.execute(
        'ALTER TABLE user_profile ADD COLUMN photo_path TEXT',
      );

      print('PHOTO_PATH COLUMN ADDED SUCCESSFULLY');
    }
  }

  // Add theme_mode safely to databases created by earlier app versions.
  Future<void> _ensureThemeModeColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(user_profile)');
    final hasThemeMode = columns.any((column) => column['name'] == 'theme_mode');
    if (!hasThemeMode) {
      await db.execute("ALTER TABLE user_profile ADD COLUMN theme_mode TEXT DEFAULT 'dark'");
      print('THEME_MODE COLUMN ADDED SUCCESSFULLY');
    }
  }

  // ==========================================
  // DEFAULT PROFILE
  // ==========================================

  Future<void> _insertDefaultProfile(Database db) async {
    await db.insert(
      'user_profile',
      {
        'id': 1,
        'display_name': 'Alex Rahman',
        'username': '@alexmusic',
        'bio': 'Music lover. Always looking for the story behind the song.',
        'accent_color': 'Green',
        'photo_path': null,
        'theme_mode': 'dark',
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // ==========================================
  // MULTIPLE LOCAL PROFILES (DATABASE V9)
  // ==========================================

  Future<void> _ensureProfileIdentitySchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        display_name TEXT NOT NULL,
        username TEXT NOT NULL,
        bio TEXT NOT NULL DEFAULT '',
        accent_color TEXT NOT NULL DEFAULT 'Purple',
        theme_mode TEXT NOT NULL DEFAULT 'dark',
        photo_path TEXT,
        role TEXT NOT NULL DEFAULT 'user',
        pin_enabled INTEGER NOT NULL DEFAULT 0,
        pin_salt TEXT,
        pin_hash TEXT,
        recovery_question TEXT,
        recovery_answer_hash TEXT,
        created_at TEXT NOT NULL,
        last_used_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_state (
        state_key TEXT PRIMARY KEY,
        state_value TEXT NOT NULL
      )
    ''');

    // Preserve the existing single profile as the first Owner profile.
    final profileCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM profiles'),
    ) ?? 0;

    if (profileCount == 0) {
      final legacyRows = await db.query(
        'user_profile',
        where: 'id = ?',
        whereArgs: [1],
        limit: 1,
      );
      final legacy = legacyRows.isEmpty ? <String, dynamic>{} : legacyRows.first;
      final now = DateTime.now().toIso8601String();

      await db.insert('profiles', {
        'id': 1,
        'display_name': legacy['display_name']?.toString() ?? 'Music Owner',
        'username': legacy['username']?.toString() ?? '@owner',
        'bio': legacy['bio']?.toString() ?? '',
        'accent_color': legacy['accent_color']?.toString() ?? 'Purple',
        'theme_mode': legacy['theme_mode']?.toString() ?? 'dark',
        'photo_path': legacy['photo_path']?.toString(),
        'role': 'owner',
        'pin_enabled': 0,
        'created_at': now,
        'last_used_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    final firstProfiles = await db.query('profiles', orderBy: 'id ASC', limit: 1);
    final defaultId = firstProfiles.isNotEmpty ? firstProfiles.first['id'] as int : 1;
    await db.insert('app_state', {
      'state_key': 'active_profile_id',
      'state_value': defaultId.toString(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    final owners = await db.query('profiles', where: "role = 'owner'", limit: 1);
    if (owners.isEmpty && firstProfiles.isNotEmpty) {
      await db.update('profiles', {'role': 'owner'}, where: 'id = ?', whereArgs: [defaultId]);
    }
  }

  Future<void> _ensureProfileSecurityColumns(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(profiles)');
    final names = columns.map((column) => column['name']?.toString()).toSet();
    if (!names.contains('recovery_salt')) {
      await db.execute('ALTER TABLE profiles ADD COLUMN recovery_salt TEXT');
    }
    if (!names.contains('pin_failed_attempts')) {
      await db.execute('ALTER TABLE profiles ADD COLUMN pin_failed_attempts INTEGER NOT NULL DEFAULT 0');
    }
    if (!names.contains('pin_locked_until')) {
      await db.execute('ALTER TABLE profiles ADD COLUMN pin_locked_until TEXT');
    }
    if (!names.contains('recovery_failed_attempts')) {
      await db.execute(
        'ALTER TABLE profiles ADD COLUMN recovery_failed_attempts INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!names.contains('recovery_locked_until')) {
      await db.execute(
        'ALTER TABLE profiles ADD COLUMN recovery_locked_until TEXT',
      );
    }
  }

  // PBKDF2-HMAC-SHA256 keeps PINs and recovery answers out of plaintext.
  // A per-secret random salt is stored alongside the derived hash.
  static const int _secretHashIterations = 60000;

  String _deriveSecretHash(String secret, String saltBase64) {
    final salt = base64Decode(saltBase64);
    final hmac = Hmac(sha256, utf8.encode(secret));
    final firstBlock = <int>[...salt, 0, 0, 0, 1];
    var u = hmac.convert(firstBlock).bytes;
    final result = List<int>.from(u);

    for (var iteration = 1; iteration < _secretHashIterations; iteration++) {
      u = hmac.convert(u).bytes;
      for (var i = 0; i < result.length; i++) {
        result[i] ^= u[i];
      }
    }
    return base64Encode(result);
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }

  void _validatePin(String pin) {
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      throw ArgumentError('PIN must contain 4 to 6 digits.');
    }
  }

  Future<Map<String, dynamic>> getProfileSecurity(int profileId) async {
    final db = await database;
    final rows = await db.query(
      'profiles',
      columns: [
        'id',
        'display_name',
        'role',
        'pin_enabled',
        'recovery_question',
        'pin_locked_until',
        'recovery_failed_attempts',
        'recovery_locked_until',
      ],
      where: 'id = ?',
      whereArgs: [profileId],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Profile not found.');
    return rows.first;
  }

  Future<void> setProfilePin({
    required int profileId,
    required String pin,
    required String recoveryQuestion,
    required String recoveryAnswer,
  }) async {
    _validatePin(pin);
    if (recoveryQuestion.trim().isEmpty || recoveryAnswer.trim().length < 3) {
      throw ArgumentError('Choose a recovery question and enter an answer of at least 3 characters.');
    }
    final activeId = await getActiveProfileId();
    if (profileId != activeId) {
      throw StateError('You can only configure the PIN for the active profile.');
    }

    final db = await database;
    final pinSalt = _generateSalt();
    final recoverySalt = _generateSalt();
    await db.update(
      'profiles',
      {
        'pin_enabled': 1,
        'pin_salt': pinSalt,
        'pin_hash': _deriveSecretHash(pin, pinSalt),
        'recovery_question': recoveryQuestion.trim(),
        'recovery_salt': recoverySalt,
        'recovery_answer_hash': _deriveSecretHash(recoveryAnswer.trim().toLowerCase(), recoverySalt),
        'pin_failed_attempts': 0,
        'pin_locked_until': null,
        'recovery_failed_attempts': 0,
        'recovery_locked_until': null,
      },
      where: 'id = ?',
      whereArgs: [profileId],
    );
  }

  Future<bool> verifyProfilePin(int profileId, String pin) async {
    final db = await database;
    final rows = await db.query(
      'profiles',
      columns: ['pin_enabled', 'pin_salt', 'pin_hash', 'pin_failed_attempts', 'pin_locked_until'],
      where: 'id = ?',
      whereArgs: [profileId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final profile = rows.first;
    if ((profile['pin_enabled'] as int? ?? 0) != 1) return true;

    final lockedUntilText = profile['pin_locked_until']?.toString();
    final lockedUntil = lockedUntilText == null ? null : DateTime.tryParse(lockedUntilText);
    final now = DateTime.now();
    if (lockedUntil != null && lockedUntil.isAfter(now)) return false;

    final salt = profile['pin_salt']?.toString();
    final savedHash = profile['pin_hash']?.toString();
    final matches = salt != null && savedHash != null &&
        _constantTimeEquals(_deriveSecretHash(pin, salt), savedHash);

    if (matches) {
      await db.update('profiles', {
        'pin_failed_attempts': 0,
        'pin_locked_until': null,
      }, where: 'id = ?', whereArgs: [profileId]);
      return true;
    }

    final attempts = (profile['pin_failed_attempts'] as int? ?? 0) + 1;
    await db.update('profiles', {
      'pin_failed_attempts': attempts >= 5 ? 0 : attempts,
      'pin_locked_until': attempts >= 5 ? now.add(const Duration(minutes: 1)).toIso8601String() : null,
    }, where: 'id = ?', whereArgs: [profileId]);
    return false;
  }

  Future<bool> resetProfilePinWithRecovery({
    required int profileId,
    required String recoveryAnswer,
    required String newPin,
  }) async {
    _validatePin(newPin);
    final db = await database;
    final rows = await db.query(
      'profiles',
      columns: [
        'recovery_salt',
        'recovery_answer_hash',
        'recovery_failed_attempts',
        'recovery_locked_until',
      ],
      where: 'id = ?',
      whereArgs: [profileId],
      limit: 1,
    );
    if (rows.isEmpty) return false;

    final profile = rows.first;
    final lockedUntilText = profile['recovery_locked_until']?.toString();
    final lockedUntil = lockedUntilText == null
        ? null
        : DateTime.tryParse(lockedUntilText);
    final now = DateTime.now();

    // A recovery challenge is temporarily blocked after repeated failures.
    if (lockedUntil != null && lockedUntil.isAfter(now)) {
      return false;
    }

    final salt = profile['recovery_salt']?.toString();
    final savedHash = profile['recovery_answer_hash']?.toString();
    if (salt == null || savedHash == null) return false;

    final enteredHash = _deriveSecretHash(
      recoveryAnswer.trim().toLowerCase(),
      salt,
    );

    if (!_constantTimeEquals(enteredHash, savedHash)) {
      final attempts =
          (profile['recovery_failed_attempts'] as int? ?? 0) + 1;
      final shouldLock = attempts >= 5;
      await db.update(
        'profiles',
        {
          'recovery_failed_attempts': shouldLock ? 0 : attempts,
          'recovery_locked_until': shouldLock
              ? now.add(const Duration(minutes: 1)).toIso8601String()
              : null,
        },
        where: 'id = ?',
        whereArgs: [profileId],
      );
      return false;
    }

    final newSalt = _generateSalt();
    await db.update(
      'profiles',
      {
        'pin_enabled': 1,
        'pin_salt': newSalt,
        'pin_hash': _deriveSecretHash(newPin, newSalt),
        'pin_failed_attempts': 0,
        'pin_locked_until': null,
        'recovery_failed_attempts': 0,
        'recovery_locked_until': null,
      },
      where: 'id = ?',
      whereArgs: [profileId],
    );
    return true;
  }

  Future<void> resetProfilePinAsOwner({
    required int targetProfileId,
    required String newPin,
  }) async {
    _validatePin(newPin);
    final owner = await getActiveProfile();
    if (owner?['role'] != 'owner') {
      throw StateError('Only the Owner can reset another profile PIN.');
    }
    final target = await getProfileById(targetProfileId);
    if (target == null) throw StateError('Target profile not found.');
    if (target['role'] == 'owner') {
      throw StateError('The Owner PIN must be recovered using the recovery question.');
    }
    final salt = _generateSalt();
    final db = await database;
    await db.update('profiles', {
      'pin_enabled': 1,
      'pin_salt': salt,
      'pin_hash': _deriveSecretHash(newPin, salt),
      'pin_failed_attempts': 0,
      'pin_locked_until': null,
      'recovery_failed_attempts': 0,
      'recovery_locked_until': null,
    }, where: 'id = ?', whereArgs: [targetProfileId]);
  }

  Future<void> disableProfilePin({
    required int profileId,
    required String currentPin,
  }) async {
    final activeId = await getActiveProfileId();
    if (profileId != activeId) throw StateError('You can only change the active profile PIN.');
    final valid = await verifyProfilePin(profileId, currentPin);
    if (!valid) throw StateError('Current PIN is incorrect or temporarily locked.');
    final db = await database;
    await db.update('profiles', {
      'pin_enabled': 0,
      'pin_salt': null,
      'pin_hash': null,
      'recovery_question': null,
      'recovery_salt': null,
      'recovery_answer_hash': null,
      'pin_failed_attempts': 0,
      'pin_locked_until': null,
      'recovery_failed_attempts': 0,
      'recovery_locked_until': null,
    }, where: 'id = ?', whereArgs: [profileId]);
  }

  Future<void> deleteProfile(int profileId) async {
    final activeProfile = await getActiveProfile();
    if (activeProfile?['role'] != 'owner') {
      throw StateError('Only the Owner can delete profiles.');
    }
    final target = await getProfileById(profileId);
    if (target == null) throw StateError('Profile not found.');
    if (target['role'] == 'owner') throw StateError('The Owner profile cannot be deleted.');
    if (profileId == await getActiveProfileId()) {
      throw StateError('Switch to the Owner profile before deleting another profile.');
    }

    final db = await database;
    final ownedTracks = await db.query(
      'music_tracks',
      columns: ['audio_path', 'artwork_path'],
      where: 'owner_profile_id = ?',
      whereArgs: [profileId],
    );

    await db.transaction((txn) async {
      await txn.delete('listening_history', where: 'profile_id = ?', whereArgs: [profileId]);
      await txn.delete('songs', where: 'profile_id = ?', whereArgs: [profileId]);
      await txn.delete('music_tracks', where: 'owner_profile_id = ?', whereArgs: [profileId]);
      await txn.delete('profiles', where: 'id = ?', whereArgs: [profileId]);
    });

    // Remove only app-managed files that are no longer referenced by another track.
    for (final track in ownedTracks) {
      for (final field in ['audio_path', 'artwork_path']) {
        final path = track[field]?.toString();
        if (path == null || path.isEmpty) continue;
        final references = await db.rawQuery(
          'SELECT COUNT(*) AS total FROM music_tracks WHERE audio_path = ? OR artwork_path = ?',
          [path, path],
        );
        final count = Sqflite.firstIntValue(references) ?? 0;
        if (count == 0) {
          final file = File(path);
          if (await file.exists()) await file.delete();
        }
      }
    }
  }

  Future<void> _ensureSongProfileColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(songs)');
    if (!columns.any((column) => column['name'] == 'profile_id')) {
      await db.execute('ALTER TABLE songs ADD COLUMN profile_id INTEGER NOT NULL DEFAULT 1');
    }
  }

  Future<void> _ensureListeningHistoryProfileColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(listening_history)');
    if (!columns.any((column) => column['name'] == 'profile_id')) {
      await db.execute('ALTER TABLE listening_history ADD COLUMN profile_id INTEGER NOT NULL DEFAULT 1');
    }
    await db.execute('CREATE INDEX IF NOT EXISTS idx_listening_history_profile ON listening_history(profile_id, played_at)');
  }

  Future<void> _ensurePlaybackPreferencesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profile_playback_preferences (
        profile_id INTEGER PRIMARY KEY,
        auto_play_next INTEGER NOT NULL DEFAULT 1,
        shuffle_on_start INTEGER NOT NULL DEFAULT 0,
        playback_speed REAL NOT NULL DEFAULT 1.0,
        crossfade_enabled INTEGER NOT NULL DEFAULT 0,
        crossfade_seconds INTEGER NOT NULL DEFAULT 5,
        repeat_mode TEXT NOT NULL DEFAULT 'off'
      )
    ''');
  }

  Future<Map<String, dynamic>> getPlaybackPreferences() async {
    final db = await database;
    final profileId = await getActiveProfileId();
    await db.insert(
      'profile_playback_preferences',
      {'profile_id': profileId},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    final rows = await db.query(
      'profile_playback_preferences',
      where: 'profile_id = ?',
      whereArgs: [profileId],
      limit: 1,
    );
    return rows.isEmpty
        ? <String, dynamic>{
            'profile_id': profileId,
            'auto_play_next': 1,
            'shuffle_on_start': 0,
            'playback_speed': 1.0,
            'crossfade_enabled': 0,
            'crossfade_seconds': 5,
            'repeat_mode': 'off',
          }
        : rows.first;
  }

  Future<void> savePlaybackPreferences({
    required bool autoPlayNext,
    required bool shuffleOnStart,
    required double playbackSpeed,
    required bool crossfadeEnabled,
    required int crossfadeSeconds,
    required String repeatMode,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    await db.insert(
      'profile_playback_preferences',
      {
        'profile_id': profileId,
        'auto_play_next': autoPlayNext ? 1 : 0,
        'shuffle_on_start': shuffleOnStart ? 1 : 0,
        'playback_speed': playbackSpeed.clamp(0.5, 2.0).toDouble(),
        'crossfade_enabled': crossfadeEnabled ? 1 : 0,
        'crossfade_seconds': [3, 5, 8, 10].contains(crossfadeSeconds)
            ? crossfadeSeconds
            : 5,
        'repeat_mode': ['off', 'all', 'one'].contains(repeatMode)
            ? repeatMode
            : 'off',
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> getActiveProfileId() async {
    final db = await database;
    final rows = await db.query(
      'app_state', columns: ['state_value'],
      where: 'state_key = ?', whereArgs: ['active_profile_id'], limit: 1,
    );
    if (rows.isEmpty) return 1;
    return int.tryParse(rows.first['state_value']?.toString() ?? '') ?? 1;
  }

  Future<List<Map<String, dynamic>>> getProfiles() async {
    final db = await database;
    return db.query('profiles', orderBy: "CASE role WHEN 'owner' THEN 0 WHEN 'admin' THEN 1 ELSE 2 END, last_used_at DESC, id ASC");
  }

  Future<Map<String, dynamic>?> getProfileById(int profileId) async {
    final db = await database;
    final rows = await db.query('profiles', where: 'id = ?', whereArgs: [profileId], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, dynamic>?> getActiveProfile() => getUserProfile();

  Future<int> createProfile({
    required String displayName,
    required String username,
    String bio = '',
    String accentColor = 'Purple',
  }) async {
    final name = displayName.trim();
    final cleanUsername = username.trim();
    if (name.isEmpty || cleanUsername.isEmpty) {
      throw ArgumentError('Display name and username are required.');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.insert('profiles', {
      'display_name': name,
      'username': cleanUsername.startsWith('@') ? cleanUsername : '@$cleanUsername',
      'bio': bio.trim(),
      'accent_color': accentColor,
      'theme_mode': 'dark',
      'role': 'user',
      'pin_enabled': 0,
      'created_at': now,
      'last_used_at': now,
    });
  }

  Future<void> setActiveProfile(int profileId) async {
    final db = await database;
    final rows = await db.query('profiles', columns: ['id'], where: 'id = ?', whereArgs: [profileId], limit: 1);
    if (rows.isEmpty) throw StateError('The selected profile does not exist.');
    await db.insert('app_state', {
      'state_key': 'active_profile_id', 'state_value': profileId.toString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await db.update('profiles', {'last_used_at': DateTime.now().toIso8601String()}, where: 'id = ?', whereArgs: [profileId]);
  }

  Future<bool> setProfileRole(int profileId, String role) async {
    if (role != 'admin' && role != 'user') throw ArgumentError('Role must be admin or user.');
    final db = await database;
    final active = await getActiveProfile();
    if (active?['role'] != 'owner') throw StateError('Only the Owner can change profile roles.');
    final target = await getProfileById(profileId);
    if (target == null) return false;
    if (target['role'] == 'owner') throw StateError('The Owner role cannot be changed.');
    return (await db.update('profiles', {'role': role}, where: 'id = ?', whereArgs: [profileId])) > 0;
  }

  // ==========================================
  // USERS TABLE
  // ==========================================

  Future<void> _createUsersTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL COLLATE NOCASE UNIQUE,
        email TEXT NOT NULL COLLATE NOCASE UNIQUE,
        password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL,
        login_failed_attempts INTEGER NOT NULL DEFAULT 0,
        login_locked_until TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await _ensureUserSecurityColumns(db);
    print('USERS TABLE READY');
  }

  Future<void> _ensureUserSecurityColumns(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(users)');
    final names = columns.map((column) => column['name']?.toString()).toSet();

    if (!names.contains('login_failed_attempts')) {
      await db.execute(
        'ALTER TABLE users ADD COLUMN login_failed_attempts INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!names.contains('login_locked_until')) {
      await db.execute(
        'ALTER TABLE users ADD COLUMN login_locked_until TEXT',
      );
    }
  }

  // ==========================================
  // PASSWORD SECURITY
  // ==========================================

  String _generateSalt() {
    final random = Random.secure();

    final values = List<int>.generate(
      16,
      (_) => random.nextInt(256),
    );

    return base64Encode(values);
  }

  // New account passwords use the same salted PBKDF2-HMAC-SHA256
  // derivation as profile PINs and recovery answers.
  String _hashPassword(String password, String salt) {
    return _deriveSecretHash(password, salt);
  }

  // Kept only to verify accounts created by older app versions.
  // Their hashes are upgraded transparently after a successful login.
  String _hashLegacyPassword(String password, String salt) {
    final bytes = utf8.encode('$salt$password');
    return sha256.convert(bytes).toString();
  }

  // ==========================================
  // REGISTER USER
  // ==========================================

  Future<String?> registerUser({
    required String username,
    required String email,
    required String password,
  }) async {
    try {
      final db = await database;

      final cleanUsername = username.trim();
      final cleanEmail = email.trim().toLowerCase();

      if (cleanUsername.isEmpty ||
          cleanEmail.isEmpty ||
          password.isEmpty) {
        return 'Please fill in all fields.';
      }

      final emailPattern = RegExp(
        r'^[^@]+@[^@]+\.[^@]+$',
      );

      if (!emailPattern.hasMatch(cleanEmail)) {
        return 'Please enter a valid email address.';
      }

      if (password.length < 8) {
        return 'Password must contain at least 8 characters.';
      }

      final salt = _generateSalt();

      final passwordHash = _hashPassword(
        password,
        salt,
      );

      await db.insert(
        'users',
        {
          'username': cleanUsername,
          'email': cleanEmail,
          'password_hash': passwordHash,
          'password_salt': salt,
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      print('USER REGISTERED SUCCESSFULLY');

      return null;
    } on DatabaseException catch (e) {
      print('SIGNUP DATABASE ERROR: $e');

      if (e.isUniqueConstraintError()) {
        return 'Username or email already exists.';
      }

      return 'Database error: $e';
    } catch (e) {
      print('SIGNUP ERROR: $e');

      return 'Unable to create account: $e';
    }
  }

  // ==========================================
  // LOGIN USER
  // ==========================================

  Future<Map<String, dynamic>?> loginUser({
    required String identifier,
    required String password,
  }) async {
    try {
      final db = await database;
      final cleanIdentifier = identifier.trim();

      if (cleanIdentifier.isEmpty || password.isEmpty) {
        return null;
      }

      final result = await db.query(
        'users',
        where: 'username = ? OR email = ?',
        whereArgs: [
          cleanIdentifier,
          cleanIdentifier.toLowerCase(),
        ],
        limit: 1,
      );

      if (result.isEmpty) {
        return null;
      }

      final user = result.first;
      final userId = user['id'] as int;
      final now = DateTime.now();
      final lockedUntilText = user['login_locked_until']?.toString();
      final lockedUntil = lockedUntilText == null
          ? null
          : DateTime.tryParse(lockedUntilText);

      if (lockedUntil != null && lockedUntil.isAfter(now)) {
        return null;
      }

      // Clear an expired lock before evaluating the next attempt.
      if (lockedUntil != null && !lockedUntil.isAfter(now)) {
        await db.update(
          'users',
          {
            'login_failed_attempts': 0,
            'login_locked_until': null,
          },
          where: 'id = ?',
          whereArgs: [userId],
        );
      }

      final salt = user['password_salt']?.toString() ?? '';
      final savedHash = user['password_hash']?.toString() ?? '';

      // Legacy hashes are 64-character SHA-256 hex strings. New hashes are
      // PBKDF2 output encoded as Base64.
      final isLegacyHash = RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(savedHash);
      final enteredHash = isLegacyHash
          ? _hashLegacyPassword(password, salt)
          : _hashPassword(password, salt);
      final matches = _constantTimeEquals(enteredHash, savedHash);

      if (!matches) {
        final attempts =
            (user['login_failed_attempts'] as int? ?? 0) + 1;
        final shouldLock = attempts >= 5;
        await db.update(
          'users',
          {
            'login_failed_attempts': shouldLock ? 0 : attempts,
            'login_locked_until': shouldLock
                ? now.add(const Duration(minutes: 1)).toIso8601String()
                : null,
          },
          where: 'id = ?',
          whereArgs: [userId],
        );
        return null;
      }

      // Transparently upgrade older SHA-256 password hashes after a valid
      // login, so existing accounts keep working without a password reset.
      if (isLegacyHash) {
        final upgradedSalt = _generateSalt();
        await db.update(
          'users',
          {
            'password_salt': upgradedSalt,
            'password_hash': _hashPassword(password, upgradedSalt),
          },
          where: 'id = ?',
          whereArgs: [userId],
        );
      }

      await db.update(
        'users',
        {
          'login_failed_attempts': 0,
          'login_locked_until': null,
        },
        where: 'id = ?',
        whereArgs: [userId],
      );

      return user;
    } catch (e) {
      print('LOGIN DATABASE ERROR: $e');
      return null;
    }
  }

  // ==========================================
  // GET ALL USERS
  // ==========================================

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final db = await database;

    return await db.query(
      'users',
      columns: [
        'id',
        'username',
        'email',
        'created_at',
      ],
      orderBy: 'id DESC',
    );
  }

  // ==========================================
  // CHECK USERNAME
  // ==========================================

  Future<bool> isUsernameExists(String username) async {
    final db = await database;

    final result = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [username.trim()],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  // ==========================================
  // CHECK EMAIL
  // ==========================================

  Future<bool> isEmailExists(String email) async {
    final db = await database;

    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  // ==========================================
  // GET USER PROFILE
  // ==========================================

  Future<Map<String, dynamic>?> getUserProfile() async {
    final db = await database;
    final activeId = await getActiveProfileId();
    final rows = await db.query('profiles', where: 'id = ?', whereArgs: [activeId], limit: 1);
    if (rows.isNotEmpty) return rows.first;
    final fallback = await db.query('profiles', orderBy: 'id ASC', limit: 1);
    return fallback.isEmpty ? null : fallback.first;
  }

  Future<int> updateUserProfile({
    required String displayName,
    required String username,
    required String bio,
    required String accentColor,
    String? photoPath,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final cleanUsername = username.startsWith('@') ? username : '@$username';
    final values = {
      'display_name': displayName,
      'username': cleanUsername,
      'bio': bio,
      'accent_color': accentColor,
      'photo_path': photoPath,
    };
    final updated = await db.update('profiles', values, where: 'id = ?', whereArgs: [profileId]);
    if (profileId == 1) {
      await db.update('user_profile', values, where: 'id = ?', whereArgs: [1]);
    }
    return updated;
  }

  Future<String> getThemeMode() async {
    final profile = await getUserProfile();
    return profile?['theme_mode']?.toString() ?? 'dark';
  }

  Future<void> saveThemeMode(String mode) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    await db.update('profiles', {'theme_mode': mode}, where: 'id = ?', whereArgs: [profileId]);
    if (profileId == 1) {
      await db.update('user_profile', {'theme_mode': mode}, where: 'id = ?', whereArgs: [1]);
    }
  }

  /// Saves the accent colour for the currently active local profile.
  Future<void> saveAccentColor(String colorName) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final updated = await db.update(
      'profiles',
      {'accent_color': colorName},
      where: 'id = ?',
      whereArgs: [profileId],
    );

    if (updated == 0) {
      throw StateError('The active profile could not be updated.');
    }

    // Keep the legacy single-profile table in sync for older code paths.
    if (profileId == 1) {
      await db.update(
        'user_profile',
        {'accent_color': colorName},
        where: 'id = ?',
        whereArgs: [1],
      );
    }
  }

  // ==========================================
  // INSERT SONG
  // ==========================================

  Future<int> insertSong(
    String title,
    String artist, {
    String album = '',
    String duration = '',
    String story = '',
  }) async {
    final db = await database;

    final profileId = await getActiveProfileId();
    return await db.insert('songs', {
      'title': title,
      'artist': artist,
      'album': album,
      'duration': duration,
      'story': story,
      'profile_id': profileId,
    });
  }

  // ==========================================
  // GET ALL SONGS
  // ==========================================

  Future<List<Map<String, dynamic>>> getAllSongs() async {
    final db = await database;

    final profileId = await getActiveProfileId();
    return await db.query('songs', where: 'profile_id = ?', whereArgs: [profileId], orderBy: 'id DESC');
  }

  // ==========================================
  // DELETE SONG
  // ==========================================

  Future<int> deleteSong(String title) async {
    final db = await database;

    final profileId = await getActiveProfileId();
    return await db.delete('songs', where: 'title = ? AND profile_id = ?', whereArgs: [title, profileId]);
  }

  // ==========================================
  // CHECK SAVED SONG
  // ==========================================

  Future<bool> isSongSaved(String title) async {
    final db = await database;

    final profileId = await getActiveProfileId();
    final result = await db.query('songs', where: 'title = ? AND profile_id = ?', whereArgs: [title, profileId], limit: 1);

    return result.isNotEmpty;
  }


  // ==========================================
  // IMPORTED MUSIC COLLECTION (DATABASE V7)
  // Kept separate from the legacy `songs` save-history table so existing data
  // from earlier app versions is preserved.
  // ==========================================

  Future<void> _createMusicTracksTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS music_tracks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL DEFAULT '',
        genre TEXT NOT NULL DEFAULT '',
        duration_ms INTEGER NOT NULL DEFAULT 0,
        release_year INTEGER,
        description TEXT NOT NULL DEFAULT '',
        audio_path TEXT NOT NULL,
        artwork_path TEXT,
        source_type TEXT NOT NULL DEFAULT 'imported',
        visibility TEXT NOT NULL DEFAULT 'personal',
        owner_profile_id INTEGER NOT NULL DEFAULT 1,
        file_hash TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_music_tracks_hash ON music_tracks(file_hash)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_music_tracks_title_artist ON music_tracks(title, artist)',
    );
  }

  /// Returns tracks visible to the active profile.
  /// Personal tracks are visible only to their owner; shared tracks are visible
  /// to every profile. Each row includes a computed `can_manage` flag for UI.
  Future<List<Map<String, dynamic>>> getImportedTracks() async {
    final db = await database;
    final activeProfileId = await getActiveProfileId();
    final activeProfile = await getActiveProfile();
    final activeRole = activeProfile?['role']?.toString() ?? 'user';

    final rows = await db.rawQuery(
      '''
      SELECT music_tracks.*, profiles.display_name AS owner_display_name
      FROM music_tracks
      LEFT JOIN profiles ON profiles.id = music_tracks.owner_profile_id
      WHERE music_tracks.visibility = 'shared'
         OR music_tracks.owner_profile_id = ?
      ORDER BY music_tracks.created_at DESC, music_tracks.id DESC
      ''',
      [activeProfileId],
    );

    return rows.map((row) {
      final isUploader = (row['owner_profile_id'] as int?) == activeProfileId;
      final isShared = row['visibility']?.toString() == 'shared';
      final canManage = isUploader ||
          (isShared && (activeRole == 'owner' || activeRole == 'admin'));
      return <String, dynamic>{
        ...row,
        'can_manage': canManage ? 1 : 0,
        'is_owned_by_active_profile': isUploader ? 1 : 0,
      };
    }).toList();
  }

  Future<Map<String, dynamic>?> getImportedTrackById(int id) async {
    final db = await database;
    final rows = await db.query(
      'music_tracks',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// A Music Owner can manage their own personal or shared uploads.
  /// Owner/Admin can additionally manage any item in Shared Music.
  Future<bool> canManageImportedTrack(int trackId) async {
    final track = await getImportedTrackById(trackId);
    if (track == null) return false;

    final activeProfileId = await getActiveProfileId();
    final activeProfile = await getActiveProfile();
    final role = activeProfile?['role']?.toString() ?? 'user';
    final isUploader = (track['owner_profile_id'] as int?) == activeProfileId;
    final isShared = track['visibility']?.toString() == 'shared';

    return isUploader || (isShared && (role == 'owner' || role == 'admin'));
  }

  Future<Map<String, dynamic>?> findImportedDuplicate({
    required String fileHash,
    required String title,
    required String artist,
    required String album,
  }) async {
    final db = await database;
    final activeProfileId = await getActiveProfileId();
    final byHash = await db.query(
      'music_tracks',
      where: "file_hash = ? AND (visibility = 'shared' OR owner_profile_id = ?)",
      whereArgs: [fileHash, activeProfileId],
      limit: 1,
    );
    if (byHash.isNotEmpty) return byHash.first;

    final cleanTitle = title.trim();
    final cleanArtist = artist.trim();
    if (cleanTitle.isEmpty || cleanArtist.isEmpty) return null;

    final byMetadata = await db.rawQuery(
      '''SELECT * FROM music_tracks
         WHERE LOWER(TRIM(title)) = LOWER(?)
           AND LOWER(TRIM(artist)) = LOWER(?)
           AND LOWER(TRIM(COALESCE(album, ''))) = LOWER(?)
           AND (visibility = 'shared' OR owner_profile_id = ?)
         ORDER BY id DESC LIMIT 1''',
      [cleanTitle, cleanArtist, album.trim(), activeProfileId],
    );
    return byMetadata.isEmpty ? null : byMetadata.first;
  }

  /// Inserts a track owned by the currently active profile. The caller may
  /// choose personal/shared visibility, but cannot spoof another owner ID.
  Future<int> insertImportedTrack(Map<String, dynamic> values) async {
    final db = await database;
    final visibility = values['visibility']?.toString() ?? 'personal';
    if (visibility != 'personal' && visibility != 'shared') {
      throw ArgumentError('Visibility must be personal or shared.');
    }

    final ownerProfileId = await getActiveProfileId();
    final safeValues = Map<String, dynamic>.from(values);
    safeValues.remove('id');
    safeValues['visibility'] = visibility;
    safeValues['owner_profile_id'] = ownerProfileId;

    return db.insert('music_tracks', safeValues);
  }

  /// Updates track details only when the active profile has permission.
  /// Ownership and visibility cannot be changed through this method.
  Future<int> updateImportedTrack(
    int id,
    Map<String, dynamic> values,
  ) async {
    if (!await canManageImportedTrack(id)) {
      throw StateError('You do not have permission to edit this song.');
    }

    final safeValues = Map<String, dynamic>.from(values)
      ..remove('id')
      ..remove('owner_profile_id')
      ..remove('visibility')
      ..remove('created_at');

    if (safeValues.isEmpty) return 0;
    final db = await database;
    return db.update(
      'music_tracks',
      safeValues,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a track only if the active profile is its uploader or is an
  /// Owner/Admin managing Shared Music.
  Future<int> deleteImportedTrack(int id) async {
    if (!await canManageImportedTrack(id)) {
      throw StateError('You do not have permission to delete this song.');
    }
    final db = await database;
    return db.transaction<int>((txn) async {
      await txn.delete(
        'liked_songs',
        where: 'song_key = ?',
        whereArgs: ['imported_$id'],
      );
      await txn.delete(
        'playlist_songs',
        where: 'song_key = ?',
        whereArgs: ['imported_$id'],
      );
      return txn.delete('music_tracks', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Checks whether an app-managed file is still referenced by another track.
  Future<bool> isImportedFileReferenced(
    String path, {
    int? excludingTrackId,
  }) async {
    if (path.trim().isEmpty) return false;
    final db = await database;
    final rows = await db.rawQuery(
      '''SELECT COUNT(*) AS total
         FROM music_tracks
         WHERE (audio_path = ? OR artwork_path = ?)
           AND (? IS NULL OR id != ?)''',
      [path, path, excludingTrackId, excludingTrackId],
    );
    return (Sqflite.firstIntValue(rows) ?? 0) > 0;
  }

  // ==========================================
  // LISTENING HISTORY (DATABASE V8)
  // Records song plays for the Library's Recently Played section.
  // ==========================================

  Future<void> _createListeningHistoryTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS listening_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_key TEXT NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL DEFAULT '',
        genre TEXT NOT NULL DEFAULT '',
        duration_ms INTEGER NOT NULL DEFAULT 0,
        is_imported INTEGER NOT NULL DEFAULT 0,
        played_at TEXT NOT NULL,
        profile_id INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_listening_history_song_key ON listening_history(song_key)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_listening_history_played_at ON listening_history(played_at)',
    );
  }

  Future<int> recordListeningHistory({
    required String songKey,
    required String title,
    required String artist,
    String album = '',
    String genre = '',
    int durationMs = 0,
    bool isImported = false,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.insert('listening_history', {
      'song_key': songKey,
      'title': title,
      'artist': artist,
      'album': album,
      'genre': genre,
      'duration_ms': durationMs,
      'is_imported': isImported ? 1 : 0,
      'played_at': DateTime.now().toIso8601String(),
      'profile_id': profileId,
    });
  }

  /// Returns one row per unique song, ordered by most recent play.
  /// Each row includes song_key, last_played and play_count.
  Future<List<Map<String, dynamic>>> getRecentlyPlayed({int limit = 12}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.rawQuery(
      '''
      SELECT song_key,
             MAX(played_at) AS last_played,
             COUNT(*) AS play_count
      FROM listening_history
      WHERE profile_id = ?
      GROUP BY song_key
      ORDER BY last_played DESC
      LIMIT ?
      ''',
      [profileId, limit.clamp(1, 100)],
    );
  }


  // ==========================================
  // LIKED SONGS (DATABASE V11)
  // Each profile has its own personal liked collection.
  // ==========================================

  Future<void> _createLikedSongsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS liked_songs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL,
        song_key TEXT NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        album TEXT NOT NULL DEFAULT '',
        genre TEXT NOT NULL DEFAULT '',
        duration_ms INTEGER NOT NULL DEFAULT 0,
        is_imported INTEGER NOT NULL DEFAULT 0,
        liked_at TEXT NOT NULL,
        UNIQUE(profile_id, song_key)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_liked_songs_profile_date ON liked_songs(profile_id, liked_at)',
    );
  }

  Future<bool> isSongLiked(String songKey) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final rows = await db.query(
      'liked_songs',
      columns: ['id'],
      where: 'profile_id = ? AND song_key = ?',
      whereArgs: [profileId, songKey],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Adds a song to the active profile's liked collection, or removes it
  /// when it is already liked. Returns true when the song is liked afterward.
  Future<bool> toggleLikedSong({
    required String songKey,
    required String title,
    required String artist,
    String album = '',
    String genre = '',
    int durationMs = 0,
    bool isImported = false,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();

    return db.transaction<bool>((txn) async {
      final existing = await txn.query(
        'liked_songs',
        columns: ['id'],
        where: 'profile_id = ? AND song_key = ?',
        whereArgs: [profileId, songKey],
        limit: 1,
      );

      if (existing.isNotEmpty) {
        await txn.delete(
          'liked_songs',
          where: 'profile_id = ? AND song_key = ?',
          whereArgs: [profileId, songKey],
        );
        return false;
      }

      await txn.insert('liked_songs', {
        'profile_id': profileId,
        'song_key': songKey,
        'title': title,
        'artist': artist,
        'album': album,
        'genre': genre,
        'duration_ms': durationMs,
        'is_imported': isImported ? 1 : 0,
        'liked_at': DateTime.now().toIso8601String(),
      });
      return true;
    });
  }

  Future<int> removeLikedSong(String songKey) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.delete(
      'liked_songs',
      where: 'profile_id = ? AND song_key = ?',
      whereArgs: [profileId, songKey],
    );
  }

  /// Most recently liked songs first.
  Future<List<Map<String, dynamic>>> getLikedSongs({int limit = 500}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.query(
      'liked_songs',
      where: 'profile_id = ?',
      whereArgs: [profileId],
      orderBy: 'liked_at DESC, id DESC',
      limit: limit.clamp(1, 1000).toInt(),
    );
  }

  // ==========================================
  // SONG LYRICS (DATABASE V13)
  // Lyrics are stored per song and per local profile.
  // ==========================================

  Future<void> _createSongLyricsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS song_lyrics (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL,
        song_key TEXT NOT NULL,
        lyrics_text TEXT NOT NULL,
        lyrics_format TEXT NOT NULL DEFAULT 'plain',
        updated_at TEXT NOT NULL,
        UNIQUE(profile_id, song_key)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_song_lyrics_profile_song ON song_lyrics(profile_id, song_key)',
    );
  }

  Future<Map<String, dynamic>?> getLyricsForSong(String songKey) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final rows = await db.query(
      'song_lyrics',
      where: 'profile_id = ? AND song_key = ?',
      whereArgs: [profileId, songKey],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> saveLyricsForSong({
    required String songKey,
    required String lyricsText,
    required String lyricsFormat,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    await db.insert(
      'song_lyrics',
      {
        'profile_id': profileId,
        'song_key': songKey,
        'lyrics_text': lyricsText,
        'lyrics_format': lyricsFormat,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> deleteLyricsForSong(String songKey) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.delete(
      'song_lyrics',
      where: 'profile_id = ? AND song_key = ?',
      whereArgs: [profileId, songKey],
    );
  }

  // ==========================================
  // CUSTOM PLAYLISTS (DATABASE V12)
  // Each local profile owns its own playlists.
  // ==========================================

  Future<void> _createPlaylistsTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS playlists (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        cover_path TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS playlist_songs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        playlist_id INTEGER NOT NULL,
        song_key TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        added_at TEXT NOT NULL,
        UNIQUE(playlist_id, song_key)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_playlists_profile_order ON playlists(profile_id, sort_order, updated_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_playlist_songs_order ON playlist_songs(playlist_id, position, added_at)',
    );
  }

  Future<List<Map<String, dynamic>>> getPlaylists() async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.query(
      'playlists',
      where: 'profile_id = ?',
      whereArgs: [profileId],
      orderBy: 'sort_order ASC, updated_at DESC, id DESC',
    );
  }

  Future<Map<String, dynamic>?> getPlaylistById(int playlistId) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final rows = await db.query(
      'playlists',
      where: 'id = ? AND profile_id = ?',
      whereArgs: [playlistId, profileId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> createPlaylist({
    required String name,
    String description = '',
    String? coverPath,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Playlist name cannot be empty.');
    final db = await database;
    final profileId = await getActiveProfileId();
    final sortRows = await db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next_order FROM playlists WHERE profile_id = ?',
      [profileId],
    );
    final nextOrder = (sortRows.first['next_order'] as int?) ?? 0;
    final now = DateTime.now().toIso8601String();
    return db.insert('playlists', {
      'profile_id': profileId,
      'name': cleanName,
      'description': description.trim(),
      'cover_path': coverPath,
      'created_at': now,
      'updated_at': now,
      'sort_order': nextOrder,
    });
  }

  Future<int> updatePlaylist({
    required int playlistId,
    required String name,
    String description = '',
    String? coverPath,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Playlist name cannot be empty.');
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.update(
      'playlists',
      {
        'name': cleanName,
        'description': description.trim(),
        'cover_path': coverPath,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ? AND profile_id = ?',
      whereArgs: [playlistId, profileId],
    );
  }

  Future<int> deletePlaylist(int playlistId) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.transaction<int>((txn) async {
      final rows = await txn.query(
        'playlists',
        columns: ['id'],
        where: 'id = ? AND profile_id = ?',
        whereArgs: [playlistId, profileId],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      await txn.delete('playlist_songs', where: 'playlist_id = ?', whereArgs: [playlistId]);
      return txn.delete(
        'playlists',
        where: 'id = ? AND profile_id = ?',
        whereArgs: [playlistId, profileId],
      );
    });
  }

  Future<List<Map<String, dynamic>>> getPlaylistSongKeys(int playlistId) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final owned = await db.query(
      'playlists',
      columns: ['id'],
      where: 'id = ? AND profile_id = ?',
      whereArgs: [playlistId, profileId],
      limit: 1,
    );
    if (owned.isEmpty) return [];
    return db.query(
      'playlist_songs',
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
      orderBy: 'position ASC, added_at ASC, id ASC',
    );
  }

  Future<int> addSongsToPlaylist(int playlistId, List<String> songKeys) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final cleanKeys = songKeys.map((key) => key.trim()).where((key) => key.isNotEmpty).toSet().toList();
    if (cleanKeys.isEmpty) return 0;

    return db.transaction<int>((txn) async {
      final owned = await txn.query(
        'playlists',
        columns: ['id'],
        where: 'id = ? AND profile_id = ?',
        whereArgs: [playlistId, profileId],
        limit: 1,
      );
      if (owned.isEmpty) throw StateError('Playlist not found for the active profile.');
      final maxRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(position), -1) AS max_position FROM playlist_songs WHERE playlist_id = ?',
        [playlistId],
      );
      var position = ((maxRows.first['max_position'] as int?) ?? -1) + 1;
      var added = 0;
      final now = DateTime.now().toIso8601String();
      for (final key in cleanKeys) {
        final inserted = await txn.insert(
          'playlist_songs',
          {
            'playlist_id': playlistId,
            'song_key': key,
            'position': position,
            'added_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (inserted > 0) {
          added++;
          position++;
        }
      }
      if (added > 0) {
        await txn.update('playlists', {'updated_at': now}, where: 'id = ?', whereArgs: [playlistId]);
      }
      return added;
    });
  }

  Future<int> removeSongFromPlaylist(int playlistId, String songKey) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final owned = await db.query(
      'playlists',
      columns: ['id'],
      where: 'id = ? AND profile_id = ?',
      whereArgs: [playlistId, profileId],
      limit: 1,
    );
    if (owned.isEmpty) return 0;
    final removed = await db.delete(
      'playlist_songs',
      where: 'playlist_id = ? AND song_key = ?',
      whereArgs: [playlistId, songKey],
    );
    if (removed > 0) {
      await db.update('playlists', {'updated_at': DateTime.now().toIso8601String()}, where: 'id = ?', whereArgs: [playlistId]);
    }
    return removed;
  }

  Future<void> reorderPlaylistSongs(int playlistId, List<String> orderedSongKeys) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    await db.transaction((txn) async {
      final owned = await txn.query(
        'playlists',
        columns: ['id'],
        where: 'id = ? AND profile_id = ?',
        whereArgs: [playlistId, profileId],
        limit: 1,
      );
      if (owned.isEmpty) throw StateError('Playlist not found for the active profile.');
      for (var index = 0; index < orderedSongKeys.length; index++) {
        await txn.update(
          'playlist_songs',
          {'position': index},
          where: 'playlist_id = ? AND song_key = ?',
          whereArgs: [playlistId, orderedSongKeys[index]],
        );
      }
      await txn.update('playlists', {'updated_at': DateTime.now().toIso8601String()}, where: 'id = ?', whereArgs: [playlistId]);
    });
  }



  // ==========================================
  // PREMIUM MUSIC INSIGHTS (PHASE 7)
  // Statistics are scoped to the active local profile.
  // `duration_ms` is the full track length stored when playback starts;
  // therefore listening-time totals are estimates, not measured play time.
  // ==========================================

  Future<Map<String, dynamic>> getListeningInsightsOverview({int? days}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final where = StringBuffer('profile_id = ?');
    final args = <Object?>[profileId];
    if (days != null) {
      where.write(' AND played_at >= ?');
      args.add(DateTime.now().subtract(Duration(days: days)).toIso8601String());
    }
    final rows = await db.rawQuery(
      '''SELECT COUNT(*) AS total_plays,
                COUNT(DISTINCT song_key) AS unique_songs,
                COUNT(DISTINCT LOWER(TRIM(artist))) AS unique_artists,
                COALESCE(SUM(duration_ms), 0) AS estimated_listening_ms,
                MAX(played_at) AS last_played
         FROM listening_history WHERE $where''',
      args,
    );
    return rows.isEmpty ? <String, dynamic>{} : rows.first;
  }

  Future<List<Map<String, dynamic>>> getTopListeningSongs({int? days, int limit = 5}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final where = StringBuffer('profile_id = ?');
    final args = <Object?>[profileId];
    if (days != null) {
      where.write(' AND played_at >= ?');
      args.add(DateTime.now().subtract(Duration(days: days)).toIso8601String());
    }
    args.add(limit.clamp(1, 20));
    return db.rawQuery(
      '''SELECT song_key, title, artist, album, COUNT(*) AS play_count,
                MAX(played_at) AS last_played, MAX(duration_ms) AS duration_ms
         FROM listening_history WHERE $where
         GROUP BY song_key
         ORDER BY play_count DESC, last_played DESC LIMIT ?''',
      args,
    );
  }

  Future<List<Map<String, dynamic>>> getTopListeningArtists({int? days, int limit = 5}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final where = StringBuffer("profile_id = ? AND TRIM(artist) != ''");
    final args = <Object?>[profileId];
    if (days != null) {
      where.write(' AND played_at >= ?');
      args.add(DateTime.now().subtract(Duration(days: days)).toIso8601String());
    }
    args.add(limit.clamp(1, 20));
    return db.rawQuery(
      '''SELECT MAX(artist) AS artist, COUNT(*) AS play_count,
                COUNT(DISTINCT song_key) AS unique_songs
         FROM listening_history WHERE $where
         GROUP BY LOWER(TRIM(artist))
         ORDER BY play_count DESC, artist COLLATE NOCASE ASC LIMIT ?''',
      args,
    );
  }

  Future<List<Map<String, dynamic>>> getTopListeningGenres({int? days, int limit = 5}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final where = StringBuffer('profile_id = ?');
    final args = <Object?>[profileId];
    if (days != null) {
      where.write(' AND played_at >= ?');
      args.add(DateTime.now().subtract(Duration(days: days)).toIso8601String());
    }
    args.add(limit.clamp(1, 20));
    return db.rawQuery(
      '''SELECT CASE WHEN TRIM(genre) = '' THEN 'Unknown' ELSE genre END AS genre,
                COUNT(*) AS play_count
         FROM listening_history WHERE $where
         GROUP BY LOWER(TRIM(genre))
         ORDER BY play_count DESC, genre COLLATE NOCASE ASC LIMIT ?''',
      args,
    );
  }

  Future<List<Map<String, dynamic>>> getListeningActivity({int days = 7}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final safeDays = days.clamp(1, 365).toInt();
    final from = DateTime.now()
        .subtract(Duration(days: safeDays - 1))
        .toIso8601String()
        .substring(0, 10);
    return db.rawQuery(
      '''SELECT substr(played_at, 1, 10) AS play_date, COUNT(*) AS play_count
         FROM listening_history
         WHERE profile_id = ? AND substr(played_at, 1, 10) >= ?
         GROUP BY substr(played_at, 1, 10) ORDER BY play_date ASC''',
      [profileId, from],
    );
  }

  Future<List<Map<String, dynamic>>> getListeningHistoryEntries({int limit = 12}) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.query(
      'listening_history',
      where: 'profile_id = ?',
      whereArgs: [profileId],
      orderBy: 'played_at DESC, id DESC',
      limit: limit.clamp(1, 100).toInt(),
    );
  }

  // ==========================================
  // PHASE 8.3: STORAGE & DATA MANAGEMENT
  // Counts and media-file sizes visible to the active profile.
  // No schema migration is required.
  // ==========================================

  Future<Map<String, dynamic>> getStorageOverview() async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final tracks = await getImportedTracks();

    final historyRows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM listening_history WHERE profile_id = ?',
      [profileId],
    );
    final likedRows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM liked_songs WHERE profile_id = ?',
      [profileId],
    );
    final playlistRows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM playlists WHERE profile_id = ?',
      [profileId],
    );

    final audioPaths = <String>{};
    final artworkPaths = <String>{};
    var personalTracks = 0;
    var sharedTracks = 0;

    for (final track in tracks) {
      if (track['visibility']?.toString() == 'shared') {
        sharedTracks++;
      } else {
        personalTracks++;
      }
      final audioPath = track['audio_path']?.toString().trim() ?? '';
      final artworkPath = track['artwork_path']?.toString().trim() ?? '';
      if (audioPath.isNotEmpty) audioPaths.add(audioPath);
      if (artworkPath.isNotEmpty) artworkPaths.add(artworkPath);
    }

    final allPaths = <String>{...audioPaths, ...artworkPaths};
    var audioBytes = 0;
    var artworkBytes = 0;
    var missingFiles = 0;
    final fileSizes = <String, int>{};

    Future<int?> readFileSize(String path) async {
      if (fileSizes.containsKey(path)) return fileSizes[path];
      try {
        final file = File(path);
        if (!await file.exists()) {
          fileSizes[path] = -1;
          return null;
        }
        final size = await file.length();
        fileSizes[path] = size;
        return size;
      } catch (_) {
        fileSizes[path] = -1;
        return null;
      }
    }

    for (final path in audioPaths) {
      audioBytes += await readFileSize(path) ?? 0;
    }
    for (final path in artworkPaths) {
      artworkBytes += await readFileSize(path) ?? 0;
    }
    for (final path in allPaths) {
      if ((await readFileSize(path)) == null) missingFiles++;
    }

    final uniqueStoredBytes = fileSizes.values
        .where((size) => size >= 0)
        .fold<int>(0, (total, size) => total + size);

    int countOf(List<Map<String, Object?>> rows) =>
        rows.isEmpty ? 0 : (rows.first['total'] as int? ?? 0);

    return {
      'imported_tracks': tracks.length,
      'personal_tracks': personalTracks,
      'shared_tracks': sharedTracks,
      'audio_bytes': audioBytes,
      'artwork_bytes': artworkBytes,
      'total_media_bytes': uniqueStoredBytes,
      'missing_files': missingFiles,
      'listening_history_count': countOf(historyRows),
      'liked_songs_count': countOf(likedRows),
      'playlists_count': countOf(playlistRows),
    };
  }

  /// Deletes listening records only for the active profile. This does not
  /// remove imported files, playlists, liked songs, or lyrics.
  Future<int> clearListeningHistoryForActiveProfile() async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.delete(
      'listening_history',
      where: 'profile_id = ?',
      whereArgs: [profileId],
    );
  }

  // ==========================================
  // PHASE 7.4: VISUAL ANALYTICS
  // Read-only aggregations; no schema migration is required.
  // All results are scoped to the active local profile.
  // ==========================================

  Future<List<Map<String, dynamic>>> getListeningMonthlyActivity({
    int months = 6,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final safeMonths = months.clamp(1, 24).toInt();
    final now = DateTime.now();
    final firstMonth = DateTime(now.year, now.month - (safeMonths - 1), 1);
    return db.rawQuery(
      '''SELECT substr(played_at, 1, 7) AS month_key,
                COUNT(*) AS play_count,
                COUNT(DISTINCT song_key) AS unique_songs,
                COALESCE(SUM(duration_ms), 0) AS estimated_listening_ms
         FROM listening_history
         WHERE profile_id = ? AND played_at >= ?
         GROUP BY substr(played_at, 1, 7)
         ORDER BY month_key ASC''',
      [profileId, firstMonth.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> getListeningHourlyPattern({
    int? days,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final where = StringBuffer('profile_id = ?');
    final args = <Object?>[profileId];
    if (days != null) {
      final safeDays = days.clamp(1, 3650).toInt();
      where.write(' AND played_at >= ?');
      args.add(DateTime.now().subtract(Duration(days: safeDays)).toIso8601String());
    }
    return db.rawQuery(
      '''SELECT CAST(substr(played_at, 12, 2) AS INTEGER) AS hour_of_day,
                COUNT(*) AS play_count
         FROM listening_history
         WHERE $where
         GROUP BY hour_of_day
         ORDER BY hour_of_day ASC''',
      args,
    );
  }

  Future<List<Map<String, dynamic>>> getListeningSourceMix({
    int? days,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final where = StringBuffer('profile_id = ?');
    final args = <Object?>[profileId];
    if (days != null) {
      final safeDays = days.clamp(1, 3650).toInt();
      where.write(' AND played_at >= ?');
      args.add(DateTime.now().subtract(Duration(days: safeDays)).toIso8601String());
    }
    return db.rawQuery(
      '''SELECT CASE WHEN COALESCE(is_imported, 0) = 1
                       THEN 'Imported' ELSE 'Built-in' END AS source,
                COUNT(*) AS play_count,
                COUNT(DISTINCT song_key) AS unique_songs
         FROM listening_history
         WHERE $where
         GROUP BY source
         ORDER BY play_count DESC''',
      args,
    );
  }

  // ==========================================
  // PHASE 7.2: LISTENING TRENDS & DISCOVERY SIGNALS
  // All queries are scoped to the active local profile.
  // Read-only additions; no schema migration is required.
  // ==========================================

  Future<Map<String, dynamic>> getListeningPeriodComparison({
    int days = 30,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final safeDays = days.clamp(1, 365).toInt();
    final currentEnd = DateTime.now();
    final currentStart = currentEnd.subtract(Duration(days: safeDays));
    final previousStart = currentStart.subtract(Duration(days: safeDays));

    final rows = await db.rawQuery(
      '''SELECT
           COALESCE(SUM(CASE WHEN played_at >= ? THEN 1 ELSE 0 END), 0) AS current_plays,
           COALESCE(SUM(CASE WHEN played_at >= ? AND played_at < ? THEN 1 ELSE 0 END), 0) AS previous_plays,
           COUNT(DISTINCT CASE WHEN played_at >= ? THEN song_key END) AS current_unique_songs,
           COUNT(DISTINCT CASE WHEN played_at >= ? AND played_at < ? THEN song_key END) AS previous_unique_songs
         FROM listening_history
         WHERE profile_id = ? AND played_at >= ? AND played_at < ?''',
      [
        currentStart.toIso8601String(),
        previousStart.toIso8601String(),
        currentStart.toIso8601String(),
        currentStart.toIso8601String(),
        previousStart.toIso8601String(),
        currentStart.toIso8601String(),
        profileId,
        previousStart.toIso8601String(),
        currentEnd.toIso8601String(),
      ],
    );
    return rows.isEmpty ? <String, dynamic>{} : rows.first;
  }

  Future<List<Map<String, dynamic>>> getListeningDaypartPattern({
    int days = 30,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final safeDays = days.clamp(1, 365).toInt();
    final from = DateTime.now()
        .subtract(Duration(days: safeDays))
        .toIso8601String();

    return db.rawQuery(
      '''SELECT
           CASE
             WHEN CAST(substr(played_at, 12, 2) AS INTEGER) BETWEEN 5 AND 11 THEN 'Morning'
             WHEN CAST(substr(played_at, 12, 2) AS INTEGER) BETWEEN 12 AND 16 THEN 'Afternoon'
             WHEN CAST(substr(played_at, 12, 2) AS INTEGER) BETWEEN 17 AND 21 THEN 'Evening'
             ELSE 'Night'
           END AS daypart,
           COUNT(*) AS play_count
         FROM listening_history
         WHERE profile_id = ? AND played_at >= ?
         GROUP BY daypart
         ORDER BY CASE daypart
           WHEN 'Morning' THEN 0
           WHEN 'Afternoon' THEN 1
           WHEN 'Evening' THEN 2
           ELSE 3
         END''',
      [profileId, from],
    );
  }

  Future<List<Map<String, dynamic>>> getListeningWeekdayPattern({
    int days = 90,
  }) async {
    final db = await database;
    final profileId = await getActiveProfileId();
    final safeDays = days.clamp(1, 365).toInt();
    final from = DateTime.now()
        .subtract(Duration(days: safeDays))
        .toIso8601String();

    return db.rawQuery(
      '''SELECT CAST(strftime('%w', played_at) AS INTEGER) AS weekday_index,
                COUNT(*) AS play_count
         FROM listening_history
         WHERE profile_id = ? AND played_at >= ?
         GROUP BY weekday_index
         ORDER BY weekday_index ASC''',
      [profileId, from],
    );
  }

  /// Aggregated profile-only listening signals used to rank local discovery
  /// suggestions. It intentionally returns no audio paths or personal data.
  Future<List<Map<String, dynamic>>> getListeningDiscoverySignals() async {
    final db = await database;
    final profileId = await getActiveProfileId();
    return db.rawQuery(
      '''SELECT song_key, MAX(genre) AS genre, MAX(artist) AS artist,
                COUNT(*) AS play_count, MAX(played_at) AS last_played
         FROM listening_history
         WHERE profile_id = ?
         GROUP BY song_key''',
      [profileId],
    );
  }

  // ==========================================
  // PHASE 8.4: REBASE RESTORED LOCAL FILE PATHS
  // A backup can be restored on another device where the documents
  // directory has a different absolute path. Rebase only paths that were
  // inside the original app documents directory; external paths are kept.
  // ==========================================

  Future<void> rewriteRestoredLocalPaths({
    required String sourceDocumentsPath,
    required String targetDocumentsPath,
  }) async {
    final sourcePrefix = sourceDocumentsPath
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'/+$'), '');
    final targetRoot = targetDocumentsPath;
    if (sourcePrefix.isEmpty || targetRoot.trim().isEmpty) return;

    String? rebase(String? rawPath) {
      if (rawPath == null || rawPath.trim().isEmpty) return rawPath;
      final normalized = rawPath.replaceAll('\\', '/');
      final lowerPath = normalized.toLowerCase();
      final lowerPrefix = sourcePrefix.toLowerCase();
      if (lowerPath == lowerPrefix) return targetRoot;
      if (!lowerPath.startsWith('$lowerPrefix/')) return rawPath;
      final relative = normalized.substring(sourcePrefix.length)
          .replaceFirst(RegExp(r'^/+'), '');
      if (relative.isEmpty) return targetRoot;
      return joinAll([targetRoot, ...relative.split('/')]);
    }

    final db = await database;
    await db.transaction((txn) async {
      Future<void> updatePathColumn({
        required String table,
        required String idColumn,
        required String pathColumn,
      }) async {
        final rows = await txn.query(
          table,
          columns: [idColumn, pathColumn],
        );
        for (final row in rows) {
          final oldValue = row[pathColumn]?.toString();
          final newValue = rebase(oldValue);
          if (newValue != null && newValue != oldValue) {
            await txn.update(
              table,
              {pathColumn: newValue},
              where: '$idColumn = ?',
              whereArgs: [row[idColumn]],
            );
          }
        }
      }

      await updatePathColumn(
        table: 'music_tracks', idColumn: 'id', pathColumn: 'audio_path');
      await updatePathColumn(
        table: 'music_tracks', idColumn: 'id', pathColumn: 'artwork_path');
      await updatePathColumn(
        table: 'playlists', idColumn: 'id', pathColumn: 'cover_path');
      await updatePathColumn(
        table: 'profiles', idColumn: 'id', pathColumn: 'photo_path');
      await updatePathColumn(
        table: 'user_profile', idColumn: 'id', pathColumn: 'photo_path');
    });
  }

  // ==========================================
  // CLOSE DATABASE
  // ==========================================

  Future<void> closeDatabase() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;

      print('DATABASE CLOSED');
    }
  }
}
