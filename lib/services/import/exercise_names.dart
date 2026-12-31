import '../../models/exercise.dart';
import '../../models/library.dart';

/// Finds PAL's exercise for the name another app uses.
///
/// The order of the words does not matter, so "Bench Press (Barbell)" is the
/// Barbell Bench Press. A name only counts when all its words fit: a wrong
/// guess would put someone's old weight on another exercise. Everything else is
/// left to the person.
class ExerciseNames {
  ExerciseNames(Library library) {
    for (final exercise in library.exercises) {
      for (final name in [exercise.name, ...exercise.aka]) {
        _add(name, exercise);
      }
    }
    for (final entry in _otherNames.entries) {
      final exercise = library.exercise(entry.key)!;
      for (final name in entry.value) {
        // These were chosen by hand, so they win.
        _byWords[_words(name)] = exercise;
      }
    }
  }

  final _byWords = <String, Exercise?>{};

  void _add(String name, Exercise exercise) {
    final words = _words(name);
    // Two exercises with the same words are no match at all.
    _byWords[words] = _byWords.containsKey(words) && _byWords[words] != exercise
        ? null
        : exercise;
  }

  Exercise? find(String name) => _byWords[_words(name)];

  static const _same = {
    'db': 'dumbbell',
    'dumbell': 'dumbbell',
    'bb': 'barbell',
    'kb': 'kettlebell',
    'tricep': 'triceps',
    'bicep': 'biceps',
    'ab': 'abs',
    'flye': 'fly',
    'extention': 'extension',
    'adductor': 'adduction',
    'abductor': 'abduction',
    'crossovers': 'crossover',
  };

  /// The words of [name] in one order, without what apps write differently.
  static String _words(String name) {
    final text = name
        .toLowerCase()
        .replaceAll(RegExp("['’]"), '')
        .replaceAll(RegExp('[^a-z0-9]+'), ' ')
        .replaceAllMapped(
          RegExp(r'\b(push|pull|chin|sit|step) (ups?|downs?)\b'),
          (match) => '${match[1]}${match[2]}',
        )
        .replaceAll(RegExp(r'\bskull crusher'), 'skullcrusher')
        .replaceAll(RegExp(r'\bdead lift'), 'deadlift');
    final words = {
      for (final word in text.trim().split(' ')) _singular(_same[word] ?? word),
    };
    return (words.toList()..sort()).join(' ');
  }

  static String _singular(String word) {
    if (word.endsWith('ies')) return '${word.substring(0, word.length - 3)}y';
    // "Press" and "biceps" keep theirs.
    final keep = word.endsWith('ss') || word.endsWith('ps');
    return word.endsWith('s') && !(keep && !word.endsWith('ups'))
        ? word.substring(0, word.length - 1)
        : word;
  }

  /// Names in Strong, Hevy and FitNotes that differ in more than their order.
  static const _otherNames = {
    'barbell_bench_press': ['Flat Barbell Bench Press', 'Bench Press'],
    'incline_barbell_bench_press': ['Incline Bench Press'],
    'dumbbell_bench_press': ['Flat Dumbbell Bench Press'],
    'incline_dumbbell_press': [
      'Incline Bench Press (Dumbbell)',
      'Incline Dumbbell Bench Press',
    ],
    'machine_chest_press': ['Seated Machine Chest Press'],
    'push_up': ['Push Up (Bodyweight)'],
    'feet_elevated_push_up': ['Decline Push Up'],
    'cable_fly': [
      'Cable Fly Crossovers',
      'Chest Fly (Cable)',
      'Seated Cable Fly Crossovers',
    ],
    'pec_deck_fly': [
      'Chest Fly (Machine)',
      'Butterfly (Pec Deck)',
      'Pec Deck (Machine)',
      'Pec Deck',
      'Seated Machine Fly',
    ],
    'dumbbell_fly': ['Chest Fly (Dumbbell)', 'Flat Dumbbell Fly'],
    'chest_dip': [
      'Dips',
      'Chest Dip (Weighted)',
      'Triceps Dip',
      'Triceps Dip (Weighted)',
      'Parallel Bar Triceps Dip',
      'Dip (Weighted)',
    ],
    'assisted_dip': [
      'Chest Dip (Assisted)',
      'Triceps Dip (Assisted)',
      'Dip (Assisted)',
    ],
    'pull_up': ['Pull Up (Weighted)', 'Wide Pull Up', 'Pull Up (Bodyweight)'],
    'chin_up': ['Chin Up (Weighted)'],
    'assisted_pull_up': ['Chin Up (Assisted)'],
    'lat_pulldown': [
      'Lat Pulldown (Cable)',
      'Lat Pulldown (Machine)',
      'Lat Pulldown - Wide Grip (Cable)',
      'Wide Grip Lat Pulldown',
    ],
    'close_grip_pulldown': [
      'Lat Pulldown - Close Grip (Cable)',
      'Close Grip Lat Pulldown',
    ],
    'seated_cable_row': [
      'Seated Row (Cable)',
      'Seated Cable Row - V Grip (Cable)',
      'Seated Cable Row - Bar Grip',
      'Seated Cable Row - Bar Wide Grip',
      'Seated Wide Grip Row (Cable)',
    ],
    'machine_row': ['Seated Row (Machine)'],
    'barbell_row': ['Bent Over Row (Barbell)', 'Bent Over Barbell Row'],
    'one_arm_dumbbell_row': [
      'Dumbbell Row',
      'Bent Over One Arm Row (Dumbbell)',
      'Single Arm Dumbbell Row',
      'One Arm Dumbbell Row',
    ],
    't_bar_row': ['T Bar Row', 'T Bar Row (Plate Loaded)'],
    'chest_supported_dumbbell_row': [
      'Chest Supported Incline Row (Dumbbell)',
      'Incline Row (Dumbbell)',
    ],
    'inverted_row': ['Inverted Row (Bodyweight)'],
    'straight_arm_pulldown': [
      'Straight Arm Lat Pulldown (Cable)',
      'Straight Arm Cable Pushdown',
    ],
    'back_extension': [
      'Back Extension (Hyperextension)',
      'Back Extension (Weighted Hyperextension)',
    ],
    'deadlift': ['Deadlift (Barbell)'],
    'trap_bar_deadlift': ['Deadlift (Trap bar)'],
    'face_pull': ['Face Pull (Cable)'],
    'barbell_overhead_press': [
      'Overhead Press',
      'Standing Military Press (Barbell)',
      'Strict Military Press (Barbell)',
      'Seated Overhead Press (Barbell)',
      'Seated Barbell Shoulder Press',
      'Shoulder Press (Barbell)',
    ],
    'dumbbell_shoulder_press': [
      'Overhead Press (Dumbbell)',
      'Seated Overhead Press (Dumbbell)',
      'Seated Dumbbell Press',
      'Seated Dumbbell Shoulder Press',
    ],
    'machine_shoulder_press': [
      'Seated Shoulder Press (Machine)',
      'Shoulder Press (Machine Plates)',
    ],
    'dumbbell_lateral_raise': ['Lateral Raise'],
    'cable_lateral_raise': ['Single Arm Lateral Raise (Cable)'],
    'dumbbell_rear_delt_fly': [
      'Reverse Fly (Dumbbell)',
      'Rear Delt Reverse Fly (Dumbbell)',
      'Rear Delt Dumbbell Raise',
    ],
    'reverse_pec_deck': [
      'Reverse Fly (Machine)',
      'Rear Delt Reverse Fly (Machine)',
      'Rear Delt Machine Fly',
    ],
    'band_pull_apart': ['Band Pullaparts', 'Pull Apart (Band)'],
    'barbell_curl': [
      'Bicep Curl (Barbell)',
      'EZ Bar Biceps Curl',
      'EZ-Bar Curl',
    ],
    'dumbbell_curl': ['Bicep Curl (Dumbbell)'],
    'hammer_curl': ['Hammer Curl (Dumbbell)'],
    'incline_dumbbell_curl': [
      'Incline Curl (Dumbbell)',
      'Seated Incline Curl (Dumbbell)',
    ],
    'cable_curl': ['Bicep Curl (Cable)'],
    'preacher_curl': ['Preacher Curl (Barbell)', 'EZ-Bar Preacher Curl'],
    'machine_curl': ['Bicep Curl (Machine)', 'Preacher Curl (Machine)'],
    'band_curl': ['Bicep Curl (Band)'],
    'triceps_pushdown': [
      'Triceps Rope Pushdown',
      'Triceps Pushdown (Cable - Straight Bar)',
      'Triceps Pushdown (Cable)',
      'Rope Push Down',
      'V-Bar Push Down',
    ],
    'cable_overhead_triceps_extension': [
      'Overhead Triceps Extension (Cable)',
      'Cable Overhead Triceps Extension',
    ],
    'dumbbell_overhead_triceps_extension': [
      'Overhead Triceps Extension (Dumbbell)',
      'Dumbbell Overhead Triceps Extension',
    ],
    'skull_crusher': [
      'Skullcrusher (Barbell)',
      'EZ-Bar Skullcrusher',
      'Lying Triceps Extension (Barbell)',
    ],
    'close_grip_bench_press': [
      'Bench Press - Close Grip (Barbell)',
      'Close Grip Barbell Bench Press',
    ],
    'machine_triceps_extension': [
      'Seated Triceps Press (Machine)',
      'Seated Dip (Machine)',
    ],
    'barbell_back_squat': ['Squat (Barbell)', 'Full Squat'],
    'barbell_front_squat': ['Front Squat (Barbell)'],
    'goblet_squat': ['Goblet Squat (Kettlebell)', 'Goblet Squat (Dumbbell)'],
    'hack_squat': ['Hack Squat (Machine)'],
    'bodyweight_squat': ['Squat (Bodyweight)'],
    'leg_press': ['Leg Press (Machine)'],
    'bulgarian_split_squat': ['Bulgarian Split Squat (Dumbbell)'],
    'walking_lunge': ['Walking Lunge (Dumbbell)', 'Lunge (Dumbbell)'],
    'step_up': ['Step Up (Dumbbell)'],
    'leg_extension': ['Leg Extension (Machine)', 'Leg Extension Machine'],
    'romanian_deadlift': ['Romanian Deadlift (Barbell)'],
    'lying_leg_curl': ['Lying Leg Curl (Machine)'],
    'seated_leg_curl': ['Seated Leg Curl (Machine)'],
    'standing_calf_raise': ['Standing Calf Raise (Machine)'],
    'seated_calf_raise': [
      'Seated Calf Raise (Machine)',
      'Seated Calf Raise (Plate Loaded)',
    ],
    'leg_press_calf_raise': [
      'Calf Press (Machine)',
      'Calf Press on Leg Press',
      'Calf Press on Seated Leg Press',
    ],
    'single_leg_calf_raise': [
      'Single Leg Standing Calf Raise',
      'Standing Calf Raise (Bodyweight)',
    ],
    'hip_adduction': ['Hip Adduction (Machine)', 'Hip Adductor (Machine)'],
    'hip_abduction': ['Hip Abduction (Machine)', 'Hip Abductor (Machine)'],
    'barbell_hip_thrust': ['Hip Thrust (Barbell)', 'Barbell Glute Bridge'],
    'machine_hip_thrust': ['Hip Thrust (Machine)'],
    'cable_kickback': ['Glute Kickback (Cable)'],
    'machine_kickback': ['Glute Kickback (Machine)'],
    'cable_crunch': ['Crunch (Cable)'],
    'machine_crunch': ['Crunch (Machine)', 'Crunch Machine'],
    'hanging_knee_raise': [
      'Hanging Leg Raise',
      'Knee Raise (Captains Chair)',
      'Knee Raise Parallel Bars',
      'Leg Raise Parallel Bars',
    ],
    'ab_wheel_rollout': ['Ab Wheel', 'Ab-Wheel Rollout'],
    'farmers_carry': ['Farmers Walk'],
    'rowing': ['Rowing (Machine)', 'Rowing Machine'],
    'elliptical_ride': ['Elliptical Trainer', 'Elliptical Machine'],
    'bike_ride': ['Cycling (Indoor)', 'Stationary Bike', 'Spinning'],
    'treadmill_walk': ['Running (Treadmill)', 'Treadmill'],
    'stair_climb': ['Stair Machine', 'Stair Machine (Steps)', 'Stairmaster'],
  };
}
