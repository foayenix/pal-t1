import 'package:sqflite/sqflite.dart';

/// Opens the database that holds everything the person records.
///
/// [factory] is only passed by tests and desktop builds, which use SQLite
/// through FFI.
Future<Database> openAppDatabase(String path, {DatabaseFactory? factory}) =>
    (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _migrations.length,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => _migrate(db, 0, version),
        onUpgrade: _migrate,
      ),
    );

Future<void> _migrate(Database db, int from, int to) async {
  for (var version = from; version < to; version++) {
    for (final statement in _migrations[version]) {
      await db.execute(statement);
    }
  }
}

/// Tables with the person's own data, parents before children. Backups and
/// "delete everything" both go by this list.
const userTables = [
  'kv',
  'plans',
  'workouts',
  'workout_exercises',
  'sets',
  'photos',
  'body_weights',
  'check_ins',
  'scans',
];

/// One entry per version. Never change an entry that has shipped: add one.
const _migrations = [
  [
    'CREATE TABLE kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    'CREATE TABLE plans (id INTEGER PRIMARY KEY, created_at INTEGER NOT NULL, '
        'active INTEGER NOT NULL, data TEXT NOT NULL)',
    'CREATE TABLE workouts (id INTEGER PRIMARY KEY, name TEXT NOT NULL, '
        'plan_day TEXT, started_at INTEGER NOT NULL, finished_at INTEGER)',
    'CREATE INDEX workouts_finished ON workouts (finished_at)',
    'CREATE TABLE workout_exercises (id INTEGER PRIMARY KEY, '
        'workout_id INTEGER NOT NULL REFERENCES workouts (id) '
        'ON DELETE CASCADE, position INTEGER NOT NULL, '
        'exercise TEXT NOT NULL, target TEXT NOT NULL, effort TEXT)',
    'CREATE INDEX workout_exercises_workout ON workout_exercises (workout_id)',
    'CREATE INDEX workout_exercises_exercise ON workout_exercises (exercise)',
    'CREATE TABLE sets (id INTEGER PRIMARY KEY, '
        'workout_exercise_id INTEGER NOT NULL REFERENCES '
        'workout_exercises (id) ON DELETE CASCADE, position INTEGER NOT NULL, '
        'weight_kg REAL, reps INTEGER NOT NULL, '
        'warmup INTEGER NOT NULL DEFAULT 0, done_at INTEGER)',
    'CREATE INDEX sets_exercise ON sets (workout_exercise_id)',
    'CREATE TABLE photos (id INTEGER PRIMARY KEY, taken_at INTEGER NOT NULL, '
        'pose TEXT NOT NULL, file TEXT NOT NULL)',
    'CREATE TABLE body_weights (id INTEGER PRIMARY KEY, '
        'measured_at INTEGER NOT NULL, kg REAL NOT NULL)',
    'CREATE TABLE check_ins (id INTEGER PRIMARY KEY, '
        'created_at INTEGER NOT NULL, from_date INTEGER NOT NULL, '
        'to_date INTEGER NOT NULL, changes TEXT NOT NULL, '
        'notes TEXT NOT NULL, proposals TEXT NOT NULL, '
        'used_ai INTEGER NOT NULL)',
    'CREATE TABLE scans (id INTEGER PRIMARY KEY, scanned_at INTEGER NOT NULL, '
        'equipment TEXT NOT NULL)',
  ],
  [
    // The app that a workout from before PAL came from.
    'ALTER TABLE workouts ADD COLUMN source TEXT',
  ],
];

DateTime dateFrom(Object? millis) =>
    DateTime.fromMillisecondsSinceEpoch(millis! as int);

DateTime? dateOrNull(Object? millis) =>
    millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis as int);
