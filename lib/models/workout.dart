/// How hard the last sets of an exercise felt.
enum Effort {
  easy('Easy', '4 or more reps left'),
  right('Right', '1 to 3 reps left'),
  hard('Too hard', 'Nothing left, or form broke');

  const Effort(this.label, this.detail);

  final String label;
  final String detail;
}

/// Why a target looks the way it does.
enum TargetReason {
  first,
  addWeight,
  addReps,
  repeat,
  backOff,
  plateau,
  comeback,
  lessHelp,
  moveUp,
  custom,
}

/// What to aim for in one exercise today, with the reason in plain words.
class Target {
  const Target({
    required this.sets,
    required this.repMin,
    required this.repMax,
    required this.aim,
    required this.rest,
    required this.reason,
    required this.why,
    this.weightKg,
  });

  factory Target.fromJson(Map<String, dynamic> json) => Target(
        sets: json['sets'] as int,
        repMin: json['repMin'] as int,
        repMax: json['repMax'] as int,
        aim: json['aim'] as int,
        rest: json['rest'] as int,
        weightKg: (json['weightKg'] as num?)?.toDouble(),
        reason: TargetReason.values.byName(json['reason'] as String),
        why: json['why'] as String,
      );

  final int sets;
  final int repMin;
  final int repMax;

  /// The reps, seconds or minutes to reach in each set today.
  final int aim;
  final int rest;

  /// Null when there is no history to base a weight on, or none is needed.
  final double? weightKg;
  final TargetReason reason;
  final String why;

  Map<String, dynamic> toJson() => {
        'sets': sets,
        'repMin': repMin,
        'repMax': repMax,
        'aim': aim,
        'rest': rest,
        'weightKg': weightKg,
        'reason': reason.name,
        'why': why,
      };
}

class LoggedSet {
  const LoggedSet({
    required this.id,
    required this.reps,
    this.weightKg,
    this.warmup = false,
    this.doneAt,
  });

  final int id;

  /// Reps, seconds or minutes, depending on the exercise.
  final int reps;
  final double? weightKg;
  final bool warmup;

  /// Null while the set is still to do.
  final DateTime? doneAt;

  bool get done => doneAt != null;

  LoggedSet withReps(int reps) => LoggedSet(
        id: id,
        reps: reps,
        weightKg: weightKg,
        warmup: warmup,
        doneAt: doneAt,
      );

  LoggedSet withWeight(double? weightKg) => LoggedSet(
        id: id,
        reps: reps,
        weightKg: weightKg,
        warmup: warmup,
        doneAt: doneAt,
      );

  LoggedSet withDoneAt(DateTime? doneAt) => LoggedSet(
        id: id,
        reps: reps,
        weightKg: weightKg,
        warmup: warmup,
        doneAt: doneAt,
      );
}

class WorkoutExercise {
  const WorkoutExercise({
    required this.id,
    required this.exerciseId,
    required this.target,
    required this.sets,
    this.effort,
  });

  final int id;
  final String exerciseId;
  final Target target;
  final List<LoggedSet> sets;
  final Effort? effort;

  /// Sets that count: finished and not a warm-up.
  List<LoggedSet> get workingSets =>
      sets.where((set) => set.done && !set.warmup).toList();

  bool get finished => sets.isNotEmpty && sets.every((set) => set.done);

  /// The first set that is still to do.
  LoggedSet? get nextSet => sets.where((set) => !set.done).firstOrNull;
}

class Workout {
  const Workout({
    required this.id,
    required this.name,
    required this.startedAt,
    required this.exercises,
    this.planDayId,
    this.finishedAt,
  });

  final int id;
  final String name;
  final DateTime startedAt;
  final DateTime? finishedAt;

  /// The plan day this came from, or null for a workout made on the spot.
  final String? planDayId;
  final List<WorkoutExercise> exercises;

  Duration get duration =>
      (finishedAt ?? startedAt).difference(startedAt);

  /// The same workout with one set replaced.
  Workout withSet(LoggedSet changed) => Workout(
        id: id,
        name: name,
        startedAt: startedAt,
        finishedAt: finishedAt,
        planDayId: planDayId,
        exercises: [
          for (final exercise in exercises)
            WorkoutExercise(
              id: exercise.id,
              exerciseId: exercise.exerciseId,
              target: exercise.target,
              effort: exercise.effort,
              sets: [
                for (final set in exercise.sets)
                  set.id == changed.id ? changed : set,
              ],
            ),
        ],
      );

  int get setsDone => exercises.fold(
      0, (total, exercise) => total + exercise.workingSets.length);
}

/// One finished session of a single exercise. Newest first when in a list.
class ExerciseSession {
  const ExerciseSession({
    required this.workoutId,
    required this.date,
    required this.sets,
    this.effort,
    this.plannedSets = 0,
  });

  final int workoutId;
  final DateTime date;

  /// Working sets only, in the order they were done.
  final List<LoggedSet> sets;
  final Effort? effort;
  final int plannedSets;
}
