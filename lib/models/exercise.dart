import 'equipment.dart';
import 'muscle.dart';

/// The kind of movement. Exercises that share one can replace each other.
enum MovePattern {
  horizontalPush('horizontal_push', 'Press'),
  inclinePush('incline_push', 'Incline press'),
  verticalPush('vertical_push', 'Overhead press'),
  dip('dip', 'Dip'),
  horizontalPull('horizontal_pull', 'Row'),
  verticalPull('vertical_pull', 'Pull-down'),
  pullover('pullover', 'Pullover'),
  hinge('hinge', 'Hip hinge'),
  squat('squat', 'Squat'),
  lunge('lunge', 'Lunge'),
  hipThrust('hip_thrust', 'Hip thrust'),
  hipExtension('hip_extension', 'Kickback'),
  hipAbduction('hip_abduction', 'Outer hip'),
  hipAdduction('hip_adduction', 'Inner thigh'),
  kneeExtension('knee_extension', 'Leg extension'),
  kneeFlexion('knee_flexion', 'Leg curl'),
  calfRaise('calf_raise', 'Calf raise'),
  fly('fly', 'Fly'),
  lateralRaise('lateral_raise', 'Side raise'),
  rearFly('rear_fly', 'Rear shoulder'),
  shrug('shrug', 'Shrug'),
  curl('curl', 'Curl'),
  tricepsExtension('triceps_extension', 'Pushdown'),
  tricepsOverhead('triceps_overhead', 'Triceps extension'),
  wristCurl('wrist_curl', 'Wrist curl'),
  trunkFlexion('trunk_flexion', 'Crunch'),
  antiExtension('anti_extension', 'Plank'),
  antiRotation('anti_rotation', 'Side core'),
  backExtension('back_extension', 'Back extension'),
  carry('carry', 'Carry'),
  cardio('cardio', 'Cardio');

  const MovePattern(this.id, this.label);

  final String id;
  final String label;

  static final Map<String, MovePattern> _byId = {
    for (final pattern in values) pattern.id: pattern,
  };

  static MovePattern byId(String id) => _byId[id]!;
}

/// How the weight of an exercise is counted.
enum LoadType {
  barbell('barbell', 'on the bar'),
  dumbbell('dumbbell', 'each hand'),
  singleDumbbell('single_dumbbell', 'one weight'),
  kettlebell('kettlebell', 'one weight'),
  machine('machine', 'on the stack'),
  cable('cable', 'on the stack'),
  plates('plates', 'plates added'),
  band('band', ''),
  bodyweight('bodyweight', 'added'),
  assisted('assisted', 'of help');

  const LoadType(this.id, this.hint);

  final String id;

  /// What the number next to an exercise means, such as "each hand".
  final String hint;

  static LoadType byId(String id) => values.firstWhere((type) => type.id == id);

  /// True when the exercise can be done with nothing added.
  bool get weightOptional => this == bodyweight || this == band;
}

enum Measure { reps, seconds, minutes }

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.aka,
    required this.compound,
    required this.main,
    required this.pattern,
    required this.primary,
    required this.secondary,
    required this.needs,
    required this.load,
    required this.level,
    required this.rank,
    required this.unilateral,
    required this.measure,
    required this.harder,
    required this.pictures,
    required this.steps,
    required this.mistakes,
    required this.feel,
  });

  factory Exercise.fromJson(Map<String, dynamic> json) {
    List<Muscle> muscles(String key) => [
      for (final id in json[key] as List) Muscle.byId(id as String)!,
    ];
    return Exercise(
      id: json['id'] as String,
      name: json['name'] as String,
      aka: List<String>.from(json['aka'] as List? ?? const []),
      compound: json['compound'] as bool,
      main: json['main'] as bool? ?? false,
      pattern: MovePattern.byId(json['pattern'] as String),
      primary: muscles('primary'),
      secondary: muscles('secondary'),
      needs: [
        for (final need in json['needs'] as List) (need as String).split('|'),
      ],
      load: LoadType.byId(json['load'] as String),
      level: json['level'] as int,
      rank: json['rank'] as int,
      unilateral: json['unilateral'] as bool? ?? false,
      measure: Measure.values.byName(json['measure'] as String? ?? 'reps'),
      harder: json['harder'] as String?,
      pictures: json['pictures'] as int? ?? 0,
      steps: List<String>.from(json['steps'] as List),
      mistakes: List<String>.from(json['mistakes'] as List),
      feel: json['feel'] as String,
    );
  }

  final String id;
  final String name;
  final List<String> aka;

  /// Several joints move, so several muscles share the work.
  final bool compound;

  /// One of the lifts a strength plan is built around.
  final bool main;
  final MovePattern pattern;
  final List<Muscle> primary;
  final List<Muscle> secondary;

  /// Everything the exercise needs. Each entry lists pieces of equipment of
  /// which any one is enough.
  final List<List<String>> needs;
  final LoadType load;

  /// 1 is fine on day one, 3 needs practice or strength first.
  final int level;

  /// How often it should be picked, from 1 to 10.
  final int rank;

  /// Reps are counted for each side.
  final bool unilateral;
  final Measure measure;

  /// The next step up once a bodyweight or assisted exercise gets easy.
  final String? harder;

  /// How many drawings assets/exercises has: none, one, or two with the start
  /// and the end of the movement.
  final int pictures;
  final List<String> steps;
  final List<String> mistakes;
  final String feel;

  bool get isCardio => pattern == MovePattern.cardio;

  bool get usesWeight => load != LoadType.band && measure != Measure.minutes;

  /// The part of a set that counts for [muscle]: a full set for a main muscle,
  /// half for one that helps.
  double creditFor(Muscle muscle) {
    if (primary.contains(muscle)) return 1;
    return secondary.contains(muscle) ? .5 : 0;
  }

  Iterable<Muscle> get muscles => primary.followedBy(secondary);

  Set<MuscleGroup> get primaryGroups => {
    for (final muscle in primary) muscle.group,
  };

  bool canDoWith(Set<String> equipment) =>
      needs.every((options) => options.any(equipment.contains));

  bool usesEquipment(String equipmentId) =>
      needs.any((options) => options.contains(equipmentId));

  bool matches(String query) => matchesWords(query, [
    name,
    ...aka,
    for (final muscle in primary) ...[muscle.label, muscle.group.label],
  ]);
}
