import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/build.dart';
import '../core/widgets/body_map.dart';
import '../models/library.dart';
import '../models/privacy_text.dart';
import '../models/profile.dart';
import '../repositories/app_database.dart';
import '../repositories/plan_repository.dart';
import '../repositories/progress_repository.dart';
import '../repositories/settings_repository.dart';
import '../repositories/workout_repository.dart';
import 'backup/backup_service.dart';
import 'photos/photo_store.dart';
import 'reminders/reminders.dart';
import 'vision/recognition_api.dart';

/// Everything the screens need from outside themselves, opened once at start.
class PalServices {
  PalServices({
    required Database db,
    required this.library,
    required this.drawings,
    required this.privacy,
    required this.photos,
    required this.cache,
    required this.profile,
    required this.reminders,
    String apiUrl = '',
    RecognitionApi? api,
    this.now = DateTime.now,
  }) : settings = SettingsRepository(db),
       plans = PlanRepository(db),
       workouts = WorkoutRepository(db),
       progress = ProgressRepository(db),
       backup = BackupService(db, photos) {
    this.api =
        api ??
        RecognitionApi(
          baseUrl: apiUrl,
          installId: settings.installId,
          library: library,
        );
  }

  final Library library;
  final BodyDrawings drawings;
  final PrivacyText privacy;
  final SettingsRepository settings;
  final PlanRepository plans;
  final WorkoutRepository workouts;
  final ProgressRepository progress;
  final PhotoStore photos;
  final BackupService backup;
  late final RecognitionApi api;
  final Reminders reminders;

  /// Where a backup is written before it goes where the person wants it.
  final Directory cache;

  /// The profile as it was when the app opened.
  final Profile profile;
  final DateTime Function() now;

  static Future<PalServices> open() async {
    final support = await getApplicationSupportDirectory();
    // All at once: this is what the person waits for on every start.
    final (db, library, drawings, privacy, cache) = await (
      openAppDatabase(p.join(support.path, 'pal.db')),
      _library(),
      _text('assets/data/body_map.json').then(BodyDrawings.parse),
      _text('assets/data/privacy.json').then(
        (json) =>
            PrivacyText.parse(json, publisher: palPublisher, email: palContact),
      ),
      getTemporaryDirectory(),
    ).wait;
    final services = PalServices(
      db: db,
      library: library,
      drawings: drawings,
      privacy: privacy,
      photos: PhotoStore(Directory(p.join(support.path, 'photos'))),
      cache: cache,
      profile: await SettingsRepository(db).loadProfile(),
      reminders: PhoneReminders(),
      apiUrl: palApiUrl,
    );
    unawaited(services.clearCopies());
    return services;
  }

  static Future<Library> _library() async {
    final (exercises, equipment) = await (
      _text('assets/data/exercises.json'),
      _text('assets/data/equipment.json'),
    ).wait;
    return Library.parse(exercisesJson: exercises, equipmentJson: equipment);
  }

  /// Unlike `loadString`, this does not start another thread for a file over
  /// 50 kB, which takes longer than reading it.
  static Future<String> _text(String asset) async =>
      utf8.decode(Uint8List.sublistView(await rootBundle.load(asset)));

  /// Deletes the copies of photos and backups that other parts of the phone
  /// left behind. See [PhotoStore.deleteCopies].
  Future<void> clearCopies() async {
    await photos.deleteCopies(cache);
    // The iPhone has a second folder for them.
    if (Platform.isIOS) await photos.deleteCopies(Directory.systemTemp);
  }

  /// The same services with the profile read again, after a restore or after
  /// everything was deleted.
  Future<PalServices> reopened() async =>
      PalServices._again(this, await settings.loadProfile());

  PalServices._again(PalServices old, this.profile)
    : library = old.library,
      drawings = old.drawings,
      privacy = old.privacy,
      settings = old.settings,
      plans = old.plans,
      workouts = old.workouts,
      progress = old.progress,
      photos = old.photos,
      backup = old.backup,
      cache = old.cache,
      reminders = old.reminders,
      now = old.now {
    api = old.api;
  }
}
