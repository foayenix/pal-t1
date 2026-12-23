import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/plan.dart';

/// The current plan. Older ones are kept, so history stays explainable.
class PlanRepository {
  const PlanRepository(this._db);

  final Database _db;

  Future<Plan?> active() async {
    final rows = await _db.query(
      'plans',
      where: 'active = 1',
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Plan.fromJson(
      jsonDecode(rows.first['data'] as String) as Map<String, dynamic>,
    );
  }

  /// Puts [plan] in place of the current one, which is archived.
  Future<void> replace(Plan plan) => _db.transaction((txn) async {
        await txn.update('plans', {'active': 0});
        await txn.insert('plans', {
          'created_at': plan.createdAt.millisecondsSinceEpoch,
          'active': 1,
          'data': jsonEncode(plan.toJson()),
        });
      });

  /// Saves edits to the current plan.
  Future<void> update(Plan plan) => _db.update(
        'plans',
        {'data': jsonEncode(plan.toJson())},
        where: 'active = 1',
      );
}
