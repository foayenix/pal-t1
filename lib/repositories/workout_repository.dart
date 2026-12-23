import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/workout.dart';
import 'app_database.dart';

/// Workouts, from the first set to the history. Every change is written at
/// once, so a workout survives the app being closed halfway.
class WorkoutRepository {
  const WorkoutRepository(this._db);

  final Database _db;

  /// The workout that was started and not finished yet.
  Future<Workout?> active() async {
    final rows = await _db.query(
      'workouts',
      where: 'finished_at IS NULL',
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : (await _load(rows)).first;
  }

  Future<Workout?> byId(int id) async {
    final rows = await _db.query('workouts', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : (await _load(rows)).first;
  }

  /// Finished workouts, newest first.
  Future<List<Workout>> finished({DateTime? since, int? limit}) async {
    final rows = await _db.query(
      'workouts',
      where: 'finished_at IS NOT NULL AND started_at >= ?',
      whereArgs: [since?.millisecondsSinceEpoch ?? 0],
      orderBy: 'started_at DESC, id DESC',
      limit: limit,
    );
    return _load(rows);
  }

  Future<int> start({
    required String name,
    required String? planDayId,
    required DateTime now,
    required List<(String exerciseId, Target target)> exercises,
  }) =>
      _db.transaction((txn) async {
        final id = await txn.insert('workouts', {
          'name': name,
          'plan_day': planDayId,
          'started_at': now.millisecondsSinceEpoch,
        });
        for (final (position, (exerciseId, target)) in exercises.indexed) {
          await _insertExercise(txn, id, position, exerciseId, target);
        }
        return id;
      });

  Future<void> _insertExercise(
    DatabaseExecutor db,
    int workoutId,
    int position,
    String exerciseId,
    Target target,
  ) async {
    final id = await db.insert('workout_exercises', {
      'workout_id': workoutId,
      'position': position,
      'exercise': exerciseId,
      'target': jsonEncode(target.toJson()),
    });
    await _insertSets(db, id, target);
  }

  Future<void> _insertSets(
    DatabaseExecutor db,
    int workoutExerciseId,
    Target target,
  ) async {
    for (var i = 0; i < target.sets; i++) {
      await db.insert('sets', {
        'workout_exercise_id': workoutExerciseId,
        'position': i,
        'weight_kg': target.weightKg,
        'reps': target.aim,
      });
    }
  }

  Future<void> addExercise(int workoutId, String exerciseId, Target target) =>
      _db.transaction((txn) async {
        final position = Sqflite.firstIntValue(await txn.rawQuery(
              'SELECT MAX(position) + 1 FROM workout_exercises '
              'WHERE workout_id = ?',
              [workoutId],
            )) ??
            0;
        await _insertExercise(txn, workoutId, position, exerciseId, target);
      });

  /// Swaps an exercise that has no finished sets yet for another one.
  Future<void> replaceExercise(int id, String exerciseId, Target target) =>
      _db.transaction((txn) async {
        await txn.delete('sets',
            where: 'workout_exercise_id = ?', whereArgs: [id]);
        await txn.update(
          'workout_exercises',
          {
            'exercise': exerciseId,
            'target': jsonEncode(target.toJson()),
            'effort': null,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        await _insertSets(txn, id, target);
      });

  Future<void> removeExercise(int id) =>
      _db.delete('workout_exercises', where: 'id = ?', whereArgs: [id]);

  Future<void> setEffort(int id, Effort? effort) => _db.update(
        'workout_exercises',
        {'effort': effort?.name},
        where: 'id = ?',
        whereArgs: [id],
      );

  /// Adds a set like the last one.
  Future<void> addSet(int workoutExerciseId, Target target) =>
      _db.transaction((txn) async {
        final last = await txn.query(
          'sets',
          where: 'workout_exercise_id = ? AND warmup = 0',
          whereArgs: [workoutExerciseId],
          orderBy: 'position DESC',
          limit: 1,
        );
        await txn.insert('sets', {
          'workout_exercise_id': workoutExerciseId,
          'position': last.isEmpty ? 0 : (last.first['position'] as int) + 1,
          'weight_kg': last.isEmpty ? target.weightKg : last.first['weight_kg'],
          'reps': last.isEmpty ? target.aim : last.first['reps'],
        });
      });

  /// Puts a warm-up set before the others.
  Future<void> addWarmup(int workoutExerciseId, double? weightKg, int reps) =>
      _db.transaction((txn) async {
        final position = Sqflite.firstIntValue(await txn.rawQuery(
          'SELECT MIN(position) FROM sets WHERE workout_exercise_id = ? '
          'AND warmup = 0',
          [workoutExerciseId],
        ));
        await txn.rawUpdate(
          'UPDATE sets SET position = position + 1 '
          'WHERE workout_exercise_id = ? AND position >= ?',
          [workoutExerciseId, position ?? 0],
        );
        await txn.insert('sets', {
          'workout_exercise_id': workoutExerciseId,
          'position': position ?? 0,
          'weight_kg': weightKg,
          'reps': reps,
          'warmup': 1,
        });
      });

  Future<void> removeSet(int id) =>
      _db.delete('sets', where: 'id = ?', whereArgs: [id]);

  Future<void> saveSet(LoggedSet set) => _db.update(
        'sets',
        {
          'weight_kg': set.weightKg,
          'reps': set.reps,
          'done_at': set.doneAt?.millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [set.id],
      );

  /// Carries a changed weight over to the sets that are still to do.
  Future<void> applyWeight(
    int workoutExerciseId,
    double? weightKg,
    int afterSetId,
  ) =>
      _db.rawUpdate(
        'UPDATE sets SET weight_kg = ? WHERE workout_exercise_id = ? '
        'AND warmup = 0 AND done_at IS NULL AND position > '
        '(SELECT position FROM sets WHERE id = ?)',
        [weightKg, workoutExerciseId, afterSetId],
      );

  /// Closes a workout: unfinished sets and untouched exercises go, the rest is
  /// history.
  Future<void> finish(int id, DateTime now) => _db.transaction((txn) async {
        await txn.rawDelete(
          'DELETE FROM sets WHERE done_at IS NULL AND workout_exercise_id IN '
          '(SELECT id FROM workout_exercises WHERE workout_id = ?)',
          [id],
        );
        await txn.rawDelete(
          'DELETE FROM workout_exercises WHERE workout_id = ? AND id NOT IN '
          '(SELECT workout_exercise_id FROM sets)',
          [id],
        );
        await txn.update(
          'workouts',
          {'finished_at': now.millisecondsSinceEpoch},
          where: 'id = ?',
          whereArgs: [id],
        );
      });

  Future<void> delete(int id) =>
      _db.delete('workouts', where: 'id = ?', whereArgs: [id]);

  /// Finished sessions of one exercise, newest first.
  Future<List<ExerciseSession>> sessions(
    String exerciseId, {
    DateTime? since,
    int? before,
    int limit = 200,
  }) async {
    final rows = await _db.rawQuery(
      'SELECT e.id, e.workout_id, e.effort, e.target, w.started_at '
      'FROM workout_exercises e JOIN workouts w ON w.id = e.workout_id '
      'WHERE e.exercise = ? AND w.finished_at IS NOT NULL '
      'AND w.started_at >= ? AND w.id != ? '
      'ORDER BY w.started_at DESC, e.id DESC LIMIT ?',
      [exerciseId, since?.millisecondsSinceEpoch ?? 0, before ?? -1, limit],
    );
    if (rows.isEmpty) return const [];
    final sets = await _setsFor([for (final row in rows) row['id'] as int]);
    return [
      for (final row in rows)
        ExerciseSession(
          workoutId: row['workout_id'] as int,
          date: dateFrom(row['started_at']),
          effort: _effort(row['effort']),
          plannedSets: Target.fromJson(
            jsonDecode(row['target'] as String) as Map<String, dynamic>,
          ).sets,
          sets: [
            for (final set in sets[row['id']] ?? const <LoggedSet>[])
              if (set.done && !set.warmup) set,
          ],
        ),
    ];
  }

  /// The plan day of the last finished workout that came from a plan.
  Future<String?> lastPlanDay() async {
    final rows = await _db.query(
      'workouts',
      columns: ['plan_day'],
      where: 'finished_at IS NOT NULL AND plan_day IS NOT NULL',
      orderBy: 'started_at DESC, id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['plan_day'] as String;
  }

  Future<List<Workout>> _load(List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) return const [];
    final ids = [for (final row in rows) row['id'] as int];
    final exercises = await _db.query(
      'workout_exercises',
      where: 'workout_id IN (${_marks(ids)})',
      whereArgs: ids,
      orderBy: 'position, id',
    );
    final sets = await _setsFor([for (final e in exercises) e['id'] as int]);
    final byWorkout = <int, List<WorkoutExercise>>{};
    for (final row in exercises) {
      byWorkout.putIfAbsent(row['workout_id'] as int, () => []).add(
            WorkoutExercise(
              id: row['id'] as int,
              exerciseId: row['exercise'] as String,
              target: Target.fromJson(
                jsonDecode(row['target'] as String) as Map<String, dynamic>,
              ),
              effort: _effort(row['effort']),
              sets: sets[row['id']] ?? const [],
            ),
          );
    }
    return [
      for (final row in rows)
        Workout(
          id: row['id'] as int,
          name: row['name'] as String,
          planDayId: row['plan_day'] as String?,
          startedAt: dateFrom(row['started_at']),
          finishedAt: dateOrNull(row['finished_at']),
          exercises: byWorkout[row['id']] ?? const [],
        ),
    ];
  }

  Future<Map<int, List<LoggedSet>>> _setsFor(List<int> ids) async {
    final result = <int, List<LoggedSet>>{};
    // SQLite limits how many values one query may carry.
    for (var i = 0; i < ids.length; i += 500) {
      final part = ids.sublist(i, i + 500 > ids.length ? ids.length : i + 500);
      final rows = await _db.query(
        'sets',
        where: 'workout_exercise_id IN (${_marks(part)})',
        whereArgs: part,
        orderBy: 'position, id',
      );
      for (final row in rows) {
        result.putIfAbsent(row['workout_exercise_id'] as int, () => []).add(
              LoggedSet(
                id: row['id'] as int,
                reps: row['reps'] as int,
                weightKg: (row['weight_kg'] as num?)?.toDouble(),
                warmup: row['warmup'] == 1,
                doneAt: dateOrNull(row['done_at']),
              ),
            );
      }
    }
    return result;
  }

  static Effort? _effort(Object? name) =>
      name == null ? null : Effort.values.byName(name as String);

  static String _marks(List<Object> values) =>
      List.filled(values.length, '?').join(',');
}
