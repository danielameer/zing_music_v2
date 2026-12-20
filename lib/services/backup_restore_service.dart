import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

class BackupRestoreService {
  BackupRestoreService._();
  static final BackupRestoreService instance = BackupRestoreService._();

  static const int _formatVersion = 1;
  static const String _appId = 'zing_music_v2';

  Future<String?> chooseBackupDestination() {
    return FilePicker.getDirectoryPath(
      dialogTitle: 'Choose a folder to save the Zing Music backup',
    );
  }

  Future<String?> chooseBackupFolder() {
    return FilePicker.getDirectoryPath(
      dialogTitle: 'Select a Zing Music backup folder',
    );
  }

  Future<String> createBackup(String destinationParentPath) async {
    final destinationParent = Directory(destinationParentPath);
    if (!await destinationParent.exists()) {
      throw FileSystemException('The selected backup destination does not exist.', destinationParentPath);
    }

    final documents = await getApplicationDocumentsDirectory();
    final managedMusic = Directory(p.join(documents.path, 'zing_music'));
    final profilePhotos = Directory(p.join(documents.path, 'profile_photos'));
    _ensureOutsideManagedFolders(destinationParentPath, documents.path);

    final stamp = DateTime.now().toUtc().toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final backupRoot = Directory(p.join(destinationParentPath, 'ZingMusic_Backup_$stamp'));
    if (await backupRoot.exists()) {
      throw FileSystemException('A backup folder with this name already exists.', backupRoot.path);
    }

    final databaseFile = File(p.join(documents.path, DatabaseHelper.databaseFileName));
    await backupRoot.create(recursive: true);
    var databaseClosed = false;
    try {
      // Closing SQLite first flushes pending writes before copying the database.
      await DatabaseHelper.instance.closeDatabase();
      databaseClosed = true;
      if (!await databaseFile.exists()) {
        throw FileSystemException('The Zing Music database was not found.', databaseFile.path);
      }

      final databaseFolder = Directory(p.join(backupRoot.path, 'database'));
      final mediaFolder = Directory(p.join(backupRoot.path, 'media'));
      await databaseFolder.create(recursive: true);
      await mediaFolder.create(recursive: true);
      await databaseFile.copy(p.join(databaseFolder.path, DatabaseHelper.databaseFileName));

      final backupMusic = Directory(p.join(mediaFolder.path, 'zing_music'));
      await _copyDirectory(managedMusic, backupMusic, createWhenMissing: true);
      final backupPhotos = Directory(p.join(backupRoot.path, 'profile_photos'));
      await _copyDirectory(profilePhotos, backupPhotos, createWhenMissing: true);

      final manifest = <String, dynamic>{
        'appId': _appId,
        'backupFormatVersion': _formatVersion,
        'databaseVersion': DatabaseHelper.schemaVersion,
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
        'sourceDocumentsPath': documents.path,
        'contents': [
          'database/${DatabaseHelper.databaseFileName}',
          'media/zing_music/',
          'profile_photos/',
        ],
      };
      final manifestFile = File(p.join(backupRoot.path, 'manifest.json'));
      await manifestFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(manifest),
        flush: true,
      );
      await File(p.join(backupRoot.path, 'README.txt')).writeAsString(
        'Zing Music manual backup\n'
        'Keep this entire folder together. It contains your database, imported audio, '
        'artwork, playlist covers and profile photos.\n'
        'This backup also contains profile security data such as PIN hashes. Keep it private.\n',
        flush: true,
      );
      return backupRoot.path;
    } catch (_) {
      if (await backupRoot.exists()) {
        await backupRoot.delete(recursive: true);
      }
      rethrow;
    } finally {
      if (databaseClosed) {
        // Reopen the app database so the running application can continue.
        await DatabaseHelper.instance.database;
      }
    }
  }

  Future<Map<String, dynamic>> inspectBackup(String backupFolderPath) async {
    final root = Directory(backupFolderPath);
    if (!await root.exists()) {
      throw FileSystemException('The selected backup folder does not exist.', backupFolderPath);
    }
    final manifestFile = File(p.join(root.path, 'manifest.json'));
    final databaseFile = File(p.join(root.path, 'database', DatabaseHelper.databaseFileName));
    final mediaDirectory = Directory(p.join(root.path, 'media', 'zing_music'));
    if (!await manifestFile.exists() ||
        !await databaseFile.exists() ||
        !await mediaDirectory.exists()) {
      throw const FormatException('This folder is not a complete Zing Music backup.');
    }

    final decoded = jsonDecode(await manifestFile.readAsString());
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The backup manifest is invalid.');
    }
    final manifest = decoded;
    if (manifest['appId'] != _appId || manifest['backupFormatVersion'] != _formatVersion) {
      throw const FormatException('This backup was created by an unsupported Zing Music backup format.');
    }

    final fileSize = await databaseFile.length();
    if (fileSize < 100) {
      throw const FormatException('The backup database file is too small or incomplete.');
    }

    Database? sourceDb;
    try {
      sourceDb = await openDatabase(
        databaseFile.path,
        readOnly: true,
        singleInstance: false,
      );
      final integrityRows = await sourceDb.rawQuery('PRAGMA integrity_check');
      final integrity = integrityRows.isNotEmpty
          ? integrityRows.first.values.first?.toString().toLowerCase()
          : null;
      if (integrity != 'ok') {
        throw const FormatException('The backup database failed its integrity check.');
      }
      final versionRows = await sourceDb.rawQuery('PRAGMA user_version');
      final dbVersion = versionRows.isEmpty
          ? 0
          : int.tryParse(versionRows.first.values.first.toString()) ?? 0;
      if (dbVersion > DatabaseHelper.schemaVersion) {
        throw FormatException(
          'This backup uses database version $dbVersion, but this app supports version ${DatabaseHelper.schemaVersion}. Update Zing Music before restoring it.',
        );
      }
      manifest['verifiedDatabaseVersion'] = dbVersion;
    } finally {
      await sourceDb?.close();
    }
    return manifest;
  }

  Future<void> restoreBackup(String backupFolderPath) async {
    final manifest = await inspectBackup(backupFolderPath);
    final documents = await getApplicationDocumentsDirectory();
    final backupRoot = Directory(backupFolderPath);
    _ensureOutsideManagedFolders(backupFolderPath, documents.path);

    final sourceDocumentsPath = manifest['sourceDocumentsPath']?.toString() ?? '';
    if (sourceDocumentsPath.trim().isEmpty) {
      throw const FormatException('The backup does not contain the original app storage location.');
    }

    final currentDb = File(p.join(documents.path, DatabaseHelper.databaseFileName));
    final currentMusic = Directory(p.join(documents.path, 'zing_music'));
    final currentPhotos = Directory(p.join(documents.path, 'profile_photos'));
    final backupDb = File(p.join(backupRoot.path, 'database', DatabaseHelper.databaseFileName));
    final backupMusic = Directory(p.join(backupRoot.path, 'media', 'zing_music'));
    final backupPhotos = Directory(p.join(backupRoot.path, 'profile_photos'));

    final rollbackRoot = Directory(p.join(
      (await getTemporaryDirectory()).path,
      'zing_music_restore_rollback_${DateTime.now().microsecondsSinceEpoch}',
    ));
    final rollbackDb = File(p.join(rollbackRoot.path, 'database', DatabaseHelper.databaseFileName));
    final rollbackMusic = Directory(p.join(rollbackRoot.path, 'zing_music'));
    final rollbackPhotos = Directory(p.join(rollbackRoot.path, 'profile_photos'));
    var databaseClosed = false;
    var replacementStarted = false;
    var rollbackCanBeDeleted = false;

    try {
      await rollbackRoot.create(recursive: true);
      await DatabaseHelper.instance.closeDatabase();
      databaseClosed = true;

      if (await currentDb.exists()) {
        await rollbackDb.parent.create(recursive: true);
        await currentDb.copy(rollbackDb.path);
      }
      await _copyDirectory(currentMusic, rollbackMusic, createWhenMissing: true);
      await _copyDirectory(currentPhotos, rollbackPhotos, createWhenMissing: true);

      replacementStarted = true;
      await _deleteIfExists(currentDb);
      await _deleteIfExists(File('${currentDb.path}-wal'));
      await _deleteIfExists(File('${currentDb.path}-shm'));
      await backupDb.copy(currentDb.path);

      await _replaceDirectory(backupMusic, currentMusic);
      await _replaceDirectory(backupPhotos, currentPhotos);

      // Opening through DatabaseHelper applies any supported older-schema migrations.
      await DatabaseHelper.instance.database;
      await DatabaseHelper.instance.rewriteRestoredLocalPaths(
        sourceDocumentsPath: sourceDocumentsPath,
        targetDocumentsPath: documents.path,
      );
      rollbackCanBeDeleted = true;
    } catch (error) {
      if (replacementStarted) {
        try {
          await DatabaseHelper.instance.closeDatabase();
          await _deleteIfExists(currentDb);
          await _deleteIfExists(File('${currentDb.path}-wal'));
          await _deleteIfExists(File('${currentDb.path}-shm'));
          if (await rollbackDb.exists()) {
            await rollbackDb.copy(currentDb.path);
          }
          await _replaceDirectory(rollbackMusic, currentMusic);
          await _replaceDirectory(rollbackPhotos, currentPhotos);
          rollbackCanBeDeleted = true;
        } catch (rollbackError) {
          throw StateError('Restore failed: $error. Automatic rollback also failed: $rollbackError');
        }
      } else {
        rollbackCanBeDeleted = true;
      }
      rethrow;
    } finally {
      if (databaseClosed) {
        // Do not mask the original restore/rollback error if reopening fails.
        try {
          await DatabaseHelper.instance.database;
        } catch (_) {}
      }
      // Preserve the rollback files if automatic rollback itself failed.
      if (rollbackCanBeDeleted && await rollbackRoot.exists()) {
        await rollbackRoot.delete(recursive: true);
      }
    }
  }

  Future<void> _replaceDirectory(Directory source, Directory target) async {
    if (await target.exists()) await target.delete(recursive: true);
    await _copyDirectory(source, target, createWhenMissing: true);
  }

  Future<void> _copyDirectory(
    Directory source,
    Directory target, {
    required bool createWhenMissing,
  }) async {
    if (!await source.exists()) {
      if (createWhenMissing) await target.create(recursive: true);
      return;
    }
    await target.create(recursive: true);
    await for (final entity in source.list(recursive: true, followLinks: false)) {
      final relative = p.relative(entity.path, from: source.path);
      final destination = p.join(target.path, relative);
      if (entity is Directory) {
        await Directory(destination).create(recursive: true);
      } else if (entity is File) {
        await Directory(p.dirname(destination)).create(recursive: true);
        await entity.copy(destination);
      }
    }
  }

  Future<void> _deleteIfExists(File file) async {
    if (await file.exists()) await file.delete();
  }

  void _ensureOutsideManagedFolders(String selectedPath, String documentsPath) {
    String normalize(String path) => p.normalize(path).replaceAll('\\', '/').toLowerCase();
    final selected = normalize(selectedPath);
    for (final managedName in ['zing_music', 'profile_photos']) {
      final managed = normalize(p.join(documentsPath, managedName));
      if (selected == managed || selected.startsWith('$managed/')) {
        throw ArgumentError('Choose a folder outside Zing Music managed media folders.');
      }
    }
  }
}
