import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/format.dart';
import '../../models/muscle.dart';
import '../../providers/providers.dart';
import '../../services/photos/photo_timeline.dart';
import '../../services/training/check_in_facts.dart';
import '../../services/training/lifts.dart';

/// Every exercise in the log with how it went.
final liftsProvider = FutureProvider<List<LiftProgress>>(
  (ref) async => liftProgress(
    await ref.watch(historyProvider.future),
    ref.watch(libraryProvider),
    bodyKg: ref.watch(bodyWeightProvider),
  ),
);

final photoDaysProvider = Provider<List<PhotoDay>>(
  (ref) => photoDays(ref.watch(photosProvider).value ?? const []),
);

typedef Period = ({DateTime from, DateTime to});

/// What happened between two photos, apart from what they show.
class Meanwhile {
  const Meanwhile({
    required this.workouts,
    required this.strength,
    required this.weightChange,
  });

  final int workouts;

  /// Strength change of each area, the biggest first.
  final List<(MuscleGroup, double)> strength;

  /// In kg, or null without a body weight near both dates.
  final double? weightChange;

  bool get isEmpty => workouts == 0 && weightChange == null;
}

final meanwhileProvider = FutureProvider.family<Meanwhile, Period>((
  ref,
  period,
) async {
  final plan = await ref.watch(planProvider.future);
  final history = await ref.watch(historyProvider.future);
  final weights = await ref.watch(weightsProvider.future);
  double? weightNear(DateTime date) {
    final near =
        [
          for (final weight in weights)
            if (daysBetween(weight.date, date).abs() <= 14) weight,
        ]..sort(
          (a, b) => daysBetween(
            a.date,
            date,
          ).abs().compareTo(daysBetween(b.date, date).abs()),
        );
    return near.firstOrNull?.kg;
  }

  final facts = plan == null
      ? null
      : CheckInFacts.from(
          plan: plan,
          workouts: history,
          library: ref.watch(libraryProvider),
          from: period.from,
          to: period.to,
          bodyKg: ref.watch(bodyWeightProvider),
        );
  final before = weightNear(period.from);
  final after = weightNear(period.to);
  return Meanwhile(
    workouts: facts?.sessionsDone ?? 0,
    strength: [
      for (final entry in (facts?.strength ?? const {}).entries)
        (entry.key, entry.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2)),
    weightChange: before == null || after == null ? null : after - before,
  );
});

/// 12% as "+12%". Small changes are noise, so they read as "about the same".
String changeText(double change) {
  final percent = (change * 100).round();
  if (percent.abs() < 2) return 'about the same';
  return percent > 0 ? '+$percent%' : '$percent%';
}
