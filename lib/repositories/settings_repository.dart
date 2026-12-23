import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../models/profile.dart';

/// The profile and a few single values.
class SettingsRepository {
  const SettingsRepository(this._db);

  final Database _db;

  static const _profileKey = 'profile';
  static const _installKey = 'install';

  Future<Profile> loadProfile() async {
    final text = await _read(_profileKey);
    return text == null
        ? const Profile()
        : Profile.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  Future<void> saveProfile(Profile profile) =>
      _write(_profileKey, jsonEncode(profile.toJson()));

  /// A random id that lets the server limit how often one install may ask. It
  /// says nothing about the person or the phone.
  Future<String> installId() async {
    final saved = await _read(_installKey);
    if (saved != null) return saved;
    final random = Random.secure();
    final id = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await _write(_installKey, id);
    return id;
  }

  Future<String?> _read(String key) async {
    final rows = await _db.query('kv', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> _write(String key, String value) => _db.insert(
        'kv',
        {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
}
