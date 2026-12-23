import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/check_in.dart';
import '../models/muscle.dart';
import '../models/photo.dart';
import 'app_database.dart';

/// Photos, body weight, check-ins and scanned equipment.
class ProgressRepository {
  const ProgressRepository(this._db);

  final Database _db;

  // --- Photos ---

  /// Every photo, newest first.
  Future<List<ProgressPhoto>> photos() async => [
        for (final row
            in await _db.query('photos', orderBy: 'taken_at DESC, id DESC'))
          ProgressPhoto(
            id: row['id'] as int,
            takenAt: dateFrom(row['taken_at']),
            pose: Pose.values.byName(row['pose'] as String),
            file: row['file'] as String,
          ),
      ];

  Future<int> addPhoto({
    required DateTime takenAt,
    required Pose pose,
    required String file,
  }) =>
      _db.insert('photos', {
        'taken_at': takenAt.millisecondsSinceEpoch,
        'pose': pose.name,
        'file': file,
      });

  Future<void> movePhoto(int id, DateTime takenAt, Pose pose) => _db.update(
        'photos',
        {'taken_at': takenAt.millisecondsSinceEpoch, 'pose': pose.name},
        where: 'id = ?',
        whereArgs: [id],
      );

  Future<void> deletePhoto(int id) =>
      _db.delete('photos', where: 'id = ?', whereArgs: [id]);

  // --- Body weight ---

  /// Oldest first.
  Future<List<BodyWeight>> weights() async => [
        for (final row
            in await _db.query('body_weights', orderBy: 'measured_at, id'))
          BodyWeight(
            id: row['id'] as int,
            date: dateFrom(row['measured_at']),
            kg: (row['kg'] as num).toDouble(),
          ),
      ];

  /// Saves a weight for [date], in place of one from the same day.
  Future<void> saveWeight(DateTime date, double kg) =>
      _db.transaction((txn) async {
        final day = DateTime(date.year, date.month, date.day);
        final next = DateTime(date.year, date.month, date.day + 1);
        await txn.delete(
          'body_weights',
          where: 'measured_at >= ? AND measured_at < ?',
          whereArgs: [day.millisecondsSinceEpoch, next.millisecondsSinceEpoch],
        );
        await txn.insert('body_weights', {
          'measured_at': date.millisecondsSinceEpoch,
          'kg': kg,
        });
      });

  Future<void> deleteWeight(int id) =>
      _db.delete('body_weights', where: 'id = ?', whereArgs: [id]);

  // --- Check-ins ---

  /// Newest first.
  Future<List<CheckIn>> checkIns() async => [
        for (final row
            in await _db.query('check_ins', orderBy: 'created_at DESC, id DESC'))
          CheckIn(
            id: row['id'] as int,
            createdAt: dateFrom(row['created_at']),
            fromDate: dateFrom(row['from_date']),
            toDate: dateFrom(row['to_date']),
            changes: {
              for (final entry
                  in (jsonDecode(row['changes'] as String) as Map).entries)
                MuscleGroup.values.byName(entry.key as String):
                    Change.values.byName(entry.value as String),
            },
            notes: List<String>.from(jsonDecode(row['notes'] as String) as List),
            proposals: [
              for (final item in jsonDecode(row['proposals'] as String) as List)
                PlanProposal.fromJson(item as Map<String, dynamic>),
            ],
            usedAi: row['used_ai'] == 1,
          ),
      ];

  Future<int> addCheckIn(CheckIn checkIn) => _db.insert('check_ins', {
        'created_at': checkIn.createdAt.millisecondsSinceEpoch,
        'from_date': checkIn.fromDate.millisecondsSinceEpoch,
        'to_date': checkIn.toDate.millisecondsSinceEpoch,
        'changes': jsonEncode({
          for (final entry in checkIn.changes.entries)
            entry.key.name: entry.value.name,
        }),
        'notes': jsonEncode(checkIn.notes),
        'proposals':
            jsonEncode([for (final p in checkIn.proposals) p.toJson()]),
        'used_ai': checkIn.usedAi ? 1 : 0,
      });

  Future<void> saveProposals(int checkInId, List<PlanProposal> proposals) =>
      _db.update(
        'check_ins',
        {
          'proposals': jsonEncode([for (final p in proposals) p.toJson()]),
        },
        where: 'id = ?',
        whereArgs: [checkInId],
      );

  // --- Scans ---

  /// Equipment ids, most recently scanned first, each once.
  Future<List<String>> recentScans({int limit = 8}) async => [
        for (final row in await _db.rawQuery(
          'SELECT equipment, MAX(scanned_at) AS last FROM scans '
          'GROUP BY equipment ORDER BY last DESC LIMIT ?',
          [limit],
        ))
          row['equipment'] as String,
      ];

  Future<void> addScan(String equipmentId, DateTime now) => _db.insert(
        'scans',
        {'equipment': equipmentId, 'scanned_at': now.millisecondsSinceEpoch},
      );
}
