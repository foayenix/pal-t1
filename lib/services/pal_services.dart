import 'dart:async';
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

  /// Where a backup is written before it goes where the person wants it.
  final Directory cache;

  /// The profile as it was when the app opened.
  final Profile profile;
  final DateTime Function() now;

  static Future<PalServices> open() async {
    final support = await getApplicationSupportDirectory();
    final db = await openAppDatabase(p.join(support.path, 'pal.db'));
    final services = PalServices(
      db: db,
      library: Library.parse(
        exercisesJson: await rootBundle.loadString(
          'assets/data/exercises.json',
        ),
        equipmentJson: await rootBundle.loadString(
          'assets/data/equipment.json',
        ),
      ),
      drawings: BodyDrawings.parse(
        await rootBundle.loadString('assets/data/body_map.json'),
      ),
      privacy: PrivacyText.parse(
        await rootBundle.loadString('assets/data/privacy.json'),
        publisher: palPublisher,
        email: palContact,
      ),
      photos: PhotoStore(Directory(p.join(support.path, 'photos'))),
      cache: await getTemporaryDirectory(),
      profile: await SettingsRepository(db).loadProfile(),
      apiUrl: palApiUrl,
    );
    unawaited(services.clearCopies());
    return services;
  }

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
      now = old.now {
    api = old.api;
  }
}
