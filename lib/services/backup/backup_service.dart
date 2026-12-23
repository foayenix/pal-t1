import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../repositories/app_database.dart';
import '../photos/photo_store.dart';

/// Thrown when a file is not a PAL backup, or comes from a newer version.
class BadBackup implements Exception {
  const BadBackup(this.message);

  final String message;
}

/// Puts everything the person recorded into one ZIP file, and back.
class BackupService {
  const BackupService(this._db, this._photos);

  final Database _db;
  final PhotoStore _photos;

  static const _format = 1;
  static const _dataFile = 'pal.json';
  static const _maxFileBytes = 64 * 1024 * 1024;

  /// Writes a backup into [folder] and returns it.
  Future<File> create(Directory folder, DateTime now) async {
    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in userTables) {
      tables[table] = await _db.query(table);
    }
    final day = now.toIso8601String().substring(0, 10);
    final target = File(p.join(folder.path, 'pal-backup-$day.zip'));
    final encoder = ZipFileEncoder()..create(target.path);
    try {
      encoder.addArchiveFile(
        ArchiveFile.string(
          _dataFile,
          jsonEncode({
            'app': 'pal',
            'format': _format,
            'createdAt': now.toIso8601String(),
            'tables': tables,
          }),
        ),
      );
      for (final file in await _photos.files()) {
        // JPEGs do not get smaller, so store them as they are.
        await encoder.addFile(
          file,
          'photos/${p.basename(file.path)}',
          ZipFileEncoder.store,
        );
      }
    } finally {
      await encoder.close();
    }
    return target;
  }

  /// Replaces everything on this phone with the contents of [file].
  ///
  /// Nothing is lost when the backup turns out to be damaged: photos are added
  /// first, the data is swapped in one transaction, and only then are files
  /// that nothing points to any more removed.
  Future<void> restore(File file) async {
    final input = InputFileStream(file.path);
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeStream(input);
      } on Exception {
        throw const BadBackup('This file is not a ZIP file.');
      }
      final tables = _readTables(archive);
      await _photos.folder.create(recursive: true);
      for (final entry in archive.files) {
        final name = p.posix.basename(entry.name);
        if (!entry.isFile ||
            entry.name != 'photos/$name' ||
            !PhotoStore.isOwnName(name) ||
            entry.size > _maxFileBytes) {
          continue;
        }
        final target = _photos.file(name);
        if (!await target.exists()) await target.writeAsBytes(entry.content);
      }
      await _replaceTables(tables);
    } finally {
      await input.close();
      await _removeLooseFiles();
    }
  }

  Map<String, List<Map<String, Object?>>> _readTables(Archive archive) {
    final entry = archive.find(_dataFile);
    if (entry == null || entry.size > _maxFileBytes) {
      throw const BadBackup('This ZIP file was not made by PAL.');
    }
    try {
      final data =
          jsonDecode(utf8.decode(entry.content)) as Map<String, dynamic>;
      if (data['app'] != 'pal') {
        throw const BadBackup('This ZIP file was not made by PAL.');
      }
      if ((data['format'] as int) > _format) {
        throw const BadBackup(
          'This backup comes from a newer version of PAL. Update the app '
          'first.',
        );
      }
      final tables = data['tables'] as Map<String, dynamic>;
      return {
        for (final table in userTables)
          table: [
            for (final row in tables[table] as List? ?? const [])
              Map<String, Object?>.from(row as Map),
          ],
      };
    } on BadBackup {
      rethrow;
    } catch (_) {
      throw const BadBackup('The data in this backup is damaged.');
    }
  }

  Future<void> _replaceTables(
    Map<String, List<Map<String, Object?>>> tables,
  ) async {
    try {
      await _db.transaction((txn) async {
        for (final table in userTables.reversed) {
          await txn.delete(table);
        }
        for (final table in userTables) {
          final columns = {
            for (final column in await txn.rawQuery(
              'PRAGMA table_info($table)',
            ))
              column['name'] as String,
          };
          final batch = txn.batch();
          for (final row in tables[table]!) {
            batch.insert(table, {
              for (final entry in row.entries)
                if (columns.contains(entry.key)) entry.key: entry.value,
            });
          }
          await batch.commit(noResult: true);
        }
      });
    } on DatabaseException {
      throw const BadBackup('The data in this backup is damaged.');
    }
  }

  /// Wipes everything the person recorded, photos included.
  Future<void> deleteEverything() async {
    await _db.transaction((txn) async {
      for (final table in userTables.reversed) {
        await txn.delete(table);
      }
    });
    await _removeLooseFiles();
  }

  Future<void> _removeLooseFiles() async {
    final rows = await _db.query('photos', columns: ['file']);
    await _photos.keepOnly({for (final row in rows) row['file'] as String});
  }
}
