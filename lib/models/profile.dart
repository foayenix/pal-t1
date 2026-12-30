import 'exercise.dart';

enum Goal {
  muscle('Build muscle', 'More size. Sets of 6 to 15 reps.'),
  strength('Get stronger', 'Heavier main lifts with longer rests.'),
  fitness('Feel fit', 'A steady mix, sets of 8 to 15 reps.');

  const Goal(this.label, this.detail);

  final String label;
  final String detail;
}

enum Experience {
  beginner('New', 'Less than 6 months of regular training'),
  regular('Regular', '6 months to 2 years'),
  experienced('Experienced', 'More than 2 years');

  const Experience(this.label, this.detail);

  final String label;
  final String detail;

  /// The hardest exercise level the plan builder picks on its own.
  int get maxLevel => switch (this) {
    beginner => 1,
    regular => 2,
    experienced => 3,
  };
}

enum WeightUnit {
  kg('kg', 1),
  lb('lb', 0.45359237);

  const WeightUnit(this.label, this.inKg);

  final String label;
  final double inKg;

  double fromKg(double kg) => kg / inKg;
  double toKg(double value) => value * inKg;
}

enum GymAccess {
  gym('A gym', 'Racks, machines and cables'),
  home('Home or small gym', 'Pick what you have'),
  none('No equipment', 'Bodyweight only');

  const GymAccess(this.label, this.detail);

  final String label;
  final String detail;
}

/// Which body outline the muscle map draws.
enum BodyFigure { male, female }

enum AppearanceMode { system, light, dark }

/// The answers from the first screens and the settings.
class Profile {
  const Profile({
    this.name = '',
    this.heightCm,
    this.goal = Goal.muscle,
    this.experience = Experience.beginner,
    this.unit = WeightUnit.kg,
    this.access = GymAccess.gym,
    this.equipment = const {},
    this.minutes = 60,
    this.figure = BodyFigure.male,
    this.appearance = AppearanceMode.system,
    this.steps = const {},
    this.restTimer = true,
    this.photoReminder = true,
    this.coach = true,
    this.remindAt,
    this.quiet = const {},
    this.onboarded = false,
    this.scanConsentAt,
    this.photoConsentAt,
  });

  factory Profile.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) => json[key] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(json[key] as int);
    return Profile(
      name: json['name'] as String? ?? '',
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      goal: Goal.values.byName(json['goal'] as String),
      experience: Experience.values.byName(json['experience'] as String),
      unit: WeightUnit.values.byName(json['unit'] as String),
      access: GymAccess.values.byName(json['access'] as String),
      equipment: Set<String>.from(json['equipment'] as List),
      minutes: json['minutes'] as int,
      figure: BodyFigure.values.byName(json['figure'] as String),
      appearance: AppearanceMode.values.byName(json['appearance'] as String),
      steps: {
        for (final entry in (json['steps'] as Map).entries)
          LoadType.byId(entry.key as String): (entry.value as num).toDouble(),
      },
      restTimer: json['restTimer'] as bool,
      photoReminder: json['photoReminder'] as bool? ?? true,
      coach: json['coach'] as bool? ?? true,
      remindAt: json['remindAt'] as int?,
      quiet: {
        for (final entry in (json['quiet'] as Map? ?? const {}).entries)
          entry.key as String: DateTime.fromMillisecondsSinceEpoch(
            entry.value as int,
          ),
      },
      onboarded: json['onboarded'] as bool,
      scanConsentAt: date('scanConsentAt'),
      photoConsentAt: date('photoConsentAt'),
    );
  }

  /// What PAL calls the person, or empty.
  final String name;

  /// Null when it was not entered. Body weight has a log of its own.
  final double? heightCm;
  final Goal goal;
  final Experience experience;
  final WeightUnit unit;
  final GymAccess access;

  /// Ids of everything the person can use.
  final Set<String> equipment;
  final int minutes;
  final BodyFigure figure;
  final AppearanceMode appearance;

  /// Smallest weight jumps the person changed, in their own unit.
  final Map<LoadType, double> steps;
  final bool restTimer;

  /// Ask for new progress photos every four weeks.
  final bool photoReminder;

  /// Whether the coach may say something on Today.
  final bool coach;

  /// When the phone reminds of a training day, in minutes after midnight. Null
  /// is never.
  final int? remindAt;

  /// What the person waved away on Today, and until when it stays away.
  final Map<String, DateTime> quiet;
  final bool onboarded;

  /// When the person agreed to send equipment photos, or null.
  final DateTime? scanConsentAt;

  /// When the person agreed to send progress photos, or null.
  final DateTime? photoConsentAt;

  /// The smallest jump for [load], in the person's own unit.
  double stepFor(LoadType load) => steps[load] ?? defaultStep(load, unit);

  static double defaultStep(LoadType load, WeightUnit unit) {
    final metric = unit == WeightUnit.kg;
    return switch (load) {
      LoadType.dumbbell || LoadType.singleDumbbell => metric ? 2 : 5,
      LoadType.kettlebell => metric ? 4 : 10,
      LoadType.machine || LoadType.assisted => metric ? 5 : 10,
      LoadType.plates => metric ? 5 : 10,
      _ => metric ? 2.5 : 5,
    };
  }

  Profile copyWith({
    String? name,
    double? Function()? heightCm,
    Goal? goal,
    Experience? experience,
    WeightUnit? unit,
    GymAccess? access,
    Set<String>? equipment,
    int? minutes,
    BodyFigure? figure,
    AppearanceMode? appearance,
    Map<LoadType, double>? steps,
    bool? restTimer,
    bool? photoReminder,
    bool? coach,
    int? Function()? remindAt,
    Map<String, DateTime>? quiet,
    bool? onboarded,
    DateTime? Function()? scanConsentAt,
    DateTime? Function()? photoConsentAt,
  }) => Profile(
    name: name ?? this.name,
    heightCm: heightCm == null ? this.heightCm : heightCm(),
    goal: goal ?? this.goal,
    experience: experience ?? this.experience,
    unit: unit ?? this.unit,
    access: access ?? this.access,
    equipment: equipment ?? this.equipment,
    minutes: minutes ?? this.minutes,
    figure: figure ?? this.figure,
    appearance: appearance ?? this.appearance,
    steps: steps ?? this.steps,
    restTimer: restTimer ?? this.restTimer,
    photoReminder: photoReminder ?? this.photoReminder,
    coach: coach ?? this.coach,
    remindAt: remindAt == null ? this.remindAt : remindAt(),
    quiet: quiet ?? this.quiet,
    onboarded: onboarded ?? this.onboarded,
    scanConsentAt: scanConsentAt == null ? this.scanConsentAt : scanConsentAt(),
    photoConsentAt: photoConsentAt == null
        ? this.photoConsentAt
        : photoConsentAt(),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'heightCm': heightCm,
    'goal': goal.name,
    'experience': experience.name,
    'unit': unit.name,
    'access': access.name,
    'equipment': equipment.toList()..sort(),
    'minutes': minutes,
    'figure': figure.name,
    'appearance': appearance.name,
    'steps': {for (final entry in steps.entries) entry.key.id: entry.value},
    'restTimer': restTimer,
    'photoReminder': photoReminder,
    'coach': coach,
    'remindAt': remindAt,
    'quiet': {
      for (final entry in quiet.entries)
        entry.key: entry.value.millisecondsSinceEpoch,
    },
    'onboarded': onboarded,
    'scanConsentAt': scanConsentAt?.millisecondsSinceEpoch,
    'photoConsentAt': photoConsentAt?.millisecondsSinceEpoch,
  };
}
