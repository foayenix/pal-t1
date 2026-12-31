/// A person who has trained with PAL for a while, to look at every screen with
/// believable content.
library;

import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:pal_app/core/widgets/body_map.dart';
import 'package:pal_app/models/check_in.dart';
import 'package:pal_app/models/exercise.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/photo.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/privacy_text.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/pal_services.dart';
import 'package:pal_app/services/photos/photo_store.dart';
import 'package:pal_app/services/reminders/reminders.dart';
import 'package:pal_app/services/training/plan_builder.dart';
import 'package:pal_app/services/training/trainer.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import '../helpers.dart';
import 'fake_camera.dart';

final drawings = BodyDrawings.parse(
  File('assets/data/body_map.json').readAsStringSync(),
);

final privacy = PrivacyText.parse(
  File('assets/data/privacy.json').readAsStringSync(),
  publisher: 'Example Publisher',
  email: 'privacy@example.com',
);

/// The week from the first request: four days, arms on two of them.
const demoWeek = [
  DayFocus(1, [MuscleGroup.arms, MuscleGroup.shoulders]),
  DayFocus(2, [MuscleGroup.back, MuscleGroup.arms]),
  DayFocus(4, [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core]),
  DayFocus(5, [MuscleGroup.chest, MuscleGroup.shoulders]),
];

/// What the AI says about the demo person's photos.
const demoReview = PhotoReview(
  comparable: true,
  tip: '',
  changes: {
    MuscleGroup.chest: Change.more,
    MuscleGroup.back: Change.more,
    MuscleGroup.shoulders: Change.same,
    MuscleGroup.arms: Change.same,
    MuscleGroup.legs: Change.more,
    MuscleGroup.core: Change.unsure,
  },
);

/// Opens services on a new database.
///
/// [weeks] of training end the day before [now]. [photoMonths] photo sessions
/// are one month apart, the last one [lastPhotoDays] ago.
Future<PalServices> demo({
  required DateTime now,
  int weeks = 0,
  int photoMonths = 0,
  int lastPhotoDays = 3,
  bool onboarded = true,
  List<DayFocus> week = demoWeek,
  Profile? profile,
  RecognitionApi? api,
  Reminders? reminders,
}) async {
  final folder = await Directory.systemTemp.createTemp('pal_demo');
  final cache = await Directory('${folder.path}/cache').create();
  final person = (profile ?? gymProfile).copyWith(onboarded: onboarded);
  final services = PalServices(
    db: await openTestDatabase(),
    library: library,
    drawings: drawings,
    privacy: privacy,
    photos: PhotoStore(Directory('${folder.path}/photos')),
    cache: cache,
    profile: person,
    reminders: reminders ?? FakeReminders(),
    api: api,
    now: () => now,
  );
  await services.settings.saveProfile(person);
  if (!onboarded) return services;
  final trainer = Trainer(library, person);
  final start = now.subtract(Duration(days: weeks * 7));
  final plan = trainer.builder.build(week, now: start);
  await services.plans.replace(plan);
  await _train(services, trainer, plan, now, weeks);
  await _photograph(services, now, photoMonths, lastPhotoDays);
  for (var i = weeks; i > 0; i--) {
    final date = now.subtract(Duration(days: i * 7 - 1));
    await services.progress.saveWeight(
      date,
      78 + (weeks - i) * .09 + sin(i * 1.7) * .45,
    );
  }
  return services;
}

/// What the demo person can do on day one, in kg.
double _startKg(Exercise exercise) => switch (exercise.load) {
  LoadType.barbell => switch (exercise.pattern) {
    MovePattern.squat || MovePattern.hinge => 70,
    MovePattern.hipThrust => 60,
    MovePattern.verticalPush => 35,
    MovePattern.curl || MovePattern.tricepsExtension => 25,
    _ => 52.5,
  },
  LoadType.dumbbell || LoadType.singleDumbbell => switch (exercise.pattern) {
    MovePattern.shrug => 22,
    _ => exercise.compound ? 18 : 8,
  },
  LoadType.plates => 60,
  LoadType.cable => exercise.compound ? 40 : 15,
  LoadType.machine => exercise.compound ? 45 : 30,
  LoadType.assisted => 30,
  _ => 0,
};

Future<void> _train(
  PalServices services,
  Trainer trainer,
  Plan plan,
  DateTime now,
  int weeks,
) async {
  final random = Random(7);
  final today = DateTime(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: now.weekday - 1 + weeks * 7));
  final log = services.workouts;
  for (var week = 0; week <= weeks; week++) {
    for (final day in plan.days) {
      final at = DateTime(
        monday.year,
        monday.month,
        monday.day + week * 7 + day.weekday - 1,
        17,
        40,
      );
      if (!at.isBefore(today)) return;
      if (random.nextInt(14) == 0) continue; // life happens
      final targets = <(String, Target)>[
        for (final item in day.items)
          (
            item.exerciseId,
            trainer.target(
              item,
              await log.sessions(item.exerciseId, limit: 4),
              now: at,
            ),
          ),
      ];
      final id = await log.start(
        name: day.name,
        planDayId: day.id,
        now: at,
        exercises: targets,
      );
      final workout = (await log.active())!;
      var clock = at.add(const Duration(minutes: 6));
      for (final logged in workout.exercises) {
        final exercise = library.exercise(logged.exerciseId)!;
        final kg =
            logged.target.weightKg ??
            (exercise.load.weightOptional ? null : _startKg(exercise));
        // Strength grows fast at first, then slower, with good and bad days.
        final growth = 1 + .34 * (1 - exp(-week / 18));
        final form = .985 + random.nextDouble() * .03;
        var spare = 9;
        for (final (i, set) in logged.sets.indexed) {
          clock = clock.add(Duration(seconds: 45 + logged.target.rest));
          var reps = set.reps;
          if (exercise.load == LoadType.bodyweight &&
              exercise.measure == Measure.reps) {
            // The body counts, with or without extra weight.
            final most = 78 * 1.24 * growth * form;
            final able =
                (30 * (most / (78 + (kg ?? 0)) - 1)).floor() - (i * .7).round();
            reps = max(3, min(able, set.reps + 1));
            spare = able - reps;
          } else if (kg != null &&
              kg > 0 &&
              exercise.load != LoadType.assisted) {
            final most = _startKg(exercise) * 1.38 * growth * form;
            final able = (30 * (most / kg - 1)).floor() - (i * .7).round();
            reps = max(3, min(able - 1, set.reps + 1));
            spare = able - reps;
          }
          await log.saveSet(
            LoggedSet(id: set.id, reps: reps, weightKg: kg, doneAt: clock),
          );
        }
        await log.setEffort(
          logged.id,
          spare >= 5 ? Effort.easy : (spare < 1 ? Effort.hard : Effort.right),
        );
      }
      await log.finish(id, clock);
    }
  }
}

Future<void> _photograph(
  PalServices services,
  DateTime now,
  int months,
  int lastDays,
) async {
  await services.photos.folder.create(recursive: true);
  for (var i = 0; i < months; i++) {
    final date = DateTime(
      now.year,
      now.month - (months - 1 - i),
      now.day,
      8,
    ).subtract(Duration(days: lastDays));
    for (final pose in [Pose.front, Pose.back]) {
      final bytes = await paintedJpeg(
        MannequinScene(pose: pose, growth: months == 1 ? 0 : i / (months - 1)),
        size: const Size(600, 800),
      );
      final name = '${date.microsecondsSinceEpoch}_${pose.name}.jpg';
      services.photos.file(name).writeAsBytesSync(bytes);
      services.photos.small(name).writeAsBytesSync(bytes);
      await services.progress.addPhoto(takenAt: date, pose: pose, file: name);
    }
  }
}

/// A drawn figure in a plain room, a little broader as [growth] goes to 1. It
/// stands in for a photo of a real person.
class MannequinScene extends CustomPainter {
  const MannequinScene({
    this.pose = Pose.front,
    this.growth = 0,
    this.whiteWall = false,
  });

  final Pose pose;
  final double growth;

  /// To see whether what is drawn on top stays visible.
  final bool whiteWall;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height)
      ..scale(size.height / 800)
      ..translate(-300, -800)
      ..drawRect(
        const Rect.fromLTWH(-300, 0, 1200, 800),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, 800),
            whiteWall
                ? const [Color(0xFFFFFFFF), Color(0xFFF1F1EF)]
                : const [Color(0xFFB9B4AA), Color(0xFF8E887D)],
          ),
      )
      ..drawRect(
        const Rect.fromLTWH(-300, 690, 1200, 110),
        Paint()..color = const Color(0xFF5B544B),
      )
      ..drawRect(
        const Rect.fromLTWH(396, 90, 130, 600),
        Paint()
          ..color = whiteWall
              ? const Color(0xFFF8F8F6)
              : const Color(0xFF9D978C),
      );
    final body = drawings.outline(
      BodyFigure.male,
      const Size(420, 600),
      back: pose == Pose.back,
    );
    final box = body.getBounds();
    canvas
      ..translate(300, 712)
      // From the side the figure is simply narrower.
      ..scale((1 + growth * .12) * (pose == Pose.side ? .5 : 1), 1)
      ..translate(-box.center.dx, -box.bottom)
      ..drawPath(
        body,
        Paint()
          ..shader = ui.Gradient.linear(box.topLeft, box.bottomRight, [
            Color.lerp(
              const Color(0xFFC89B7B),
              const Color(0xFFBD8A68),
              growth,
            )!,
            const Color(0xFF8A5E45),
          ]),
      )
      ..drawPath(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 + growth * .8
          ..color = const Color(0xFF6E4733)
              .withValues(alpha: .35 + growth * .4),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(MannequinScene old) =>
      old.pose != pose || old.growth != growth;
}
