import '../../models/equipment.dart';
import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';
import 'plan_builder.dart';
import 'plates.dart';
import 'progression.dart';

/// Answers what someone can do with their equipment and what to aim for next.
class Trainer {
  Trainer(this.library, this.profile)
    : equipment = library.available(profile),
      builder = PlanBuilder(library: library, profile: profile);

  final Library library;
  final Profile profile;

  /// Ids of everything the person can use.
  final Set<String> equipment;
  final PlanBuilder builder;

  late final _progression = Progression(
    profile,
    canAddLoad: equipment.any(
      (id) =>
          id != 'resistance_bands' &&
          library.equipmentById(id)?.kind == EquipmentKind.free,
    ),
  );

  bool canDo(Exercise exercise) => exercise.canDoWith(equipment);

  Target target(
    PlanItem item,
    List<ExerciseSession> history, {
    required DateTime now,
  }) {
    final exercise = library.exercise(item.exerciseId)!;
    final harder = library.exercise(exercise.harder);
    return _progression.next(
      exercise: exercise,
      item: item,
      history: history,
      now: now,
      harder: harder != null && canDo(harder) ? harder : null,
    );
  }

  /// Lighter sets that lead up to [weightKg], or none when it is light already.
  List<({double? weightKg, int reps})> warmUp(
    Exercise exercise,
    double weightKg,
  ) {
    final unit = profile.unit;
    final step = profile.stepFor(exercise.load);
    final goal = unit.fromKg(weightKg);
    final lowest = exercise.load == LoadType.barbell ? standardBar(unit) : step;
    final sets = <({double? weightKg, int reps})>[];
    var last = 0.0;
    for (final (part, reps) in const [(.4, 8), (.6, 5), (.8, 3)]) {
      final rounded = (goal * part / step).round() * step;
      final value = rounded < lowest ? lowest : rounded;
      if (value <= last || value > goal * .85) continue;
      sets.add((weightKg: unit.toKg(value), reps: reps));
      last = value;
    }
    return sets;
  }
}

/// [items] with every lift that works several muscles before the single-muscle
/// exercises for the same muscles, or null when that is already so.
///
/// Strength grows most in what comes first, and tired triceps make a bench
/// press weaker, while a tired chest does not hold back a pushdown much.
List<PlanItem>? compoundFirst(List<PlanItem> items, Library library) {
  final sorted = [...items];
  var changed = false;
  for (var i = 1; i < sorted.length; i++) {
    final exercise = library.exercise(sorted[i].exerciseId);
    if (exercise == null || !exercise.compound || exercise.isCardio) continue;
    final muscles = exercise.muscles.toSet();
    final before = sorted.take(i).toList().indexWhere((item) {
      final other = library.exercise(item.exerciseId);
      return other != null &&
          !other.compound &&
          other.primary.any(muscles.contains);
    });
    if (before < 0) continue;
    sorted.insert(before, sorted.removeAt(i));
    changed = true;
  }
  return changed ? sorted : null;
}
