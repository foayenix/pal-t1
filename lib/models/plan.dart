import 'muscle.dart';

/// One exercise in a plan, with what to aim for.
class PlanItem {
  const PlanItem({
    required this.exerciseId,
    required this.sets,
    required this.repMin,
    required this.repMax,
    required this.rest,
  });

  factory PlanItem.fromJson(Map<String, dynamic> json) => PlanItem(
        exerciseId: json['exercise'] as String,
        sets: json['sets'] as int,
        repMin: json['repMin'] as int,
        repMax: json['repMax'] as int,
        rest: json['rest'] as int,
      );

  final String exerciseId;
  final int sets;

  /// Reps, or seconds and minutes for exercises that are timed.
  final int repMin;
  final int repMax;

  /// Rest between sets in seconds.
  final int rest;

  PlanItem copyWith({
    String? exerciseId,
    int? sets,
    int? repMin,
    int? repMax,
    int? rest,
  }) =>
      PlanItem(
        exerciseId: exerciseId ?? this.exerciseId,
        sets: sets ?? this.sets,
        repMin: repMin ?? this.repMin,
        repMax: repMax ?? this.repMax,
        rest: rest ?? this.rest,
      );

  Map<String, dynamic> toJson() => {
        'exercise': exerciseId,
        'sets': sets,
        'repMin': repMin,
        'repMax': repMax,
        'rest': rest,
      };
}

/// One training day. [weekday] uses [DateTime.monday] to [DateTime.sunday].
class PlanDay {
  const PlanDay({
    required this.id,
    required this.weekday,
    required this.groups,
    required this.items,
    this.focus,
  });

  factory PlanDay.fromJson(Map<String, dynamic> json) => PlanDay(
        id: json['id'] as String,
        weekday: json['weekday'] as int,
        groups: [
          for (final name in json['groups'] as List)
            MuscleGroup.values.byName(name as String),
        ],
        items: [
          for (final item in json['items'] as List)
            PlanItem.fromJson(item as Map<String, dynamic>),
        ],
        focus: json['focus'] as String?,
      );

  final String id;
  final int weekday;
  final List<MuscleGroup> groups;
  final List<PlanItem> items;

  /// Why the day looks the way it does, when that needs saying.
  final String? focus;

  /// "Back + Arms", or "Full body" when a day trains almost everything.
  String get name => nameFor(groups);

  static String nameFor(List<MuscleGroup> groups) {
    final set = groups.toSet();
    if (set.length >= 5) return 'Full body';
    const upper = {
      MuscleGroup.chest,
      MuscleGroup.back,
      MuscleGroup.shoulders,
      MuscleGroup.arms,
    };
    if (set.length == 4 && set.containsAll(upper)) return 'Upper body';
    if (set.isEmpty) return 'Open day';
    return groups.map((group) => group.label).join(' + ');
  }

  PlanDay copyWith({
    int? weekday,
    List<MuscleGroup>? groups,
    List<PlanItem>? items,
    String? Function()? focus,
  }) =>
      PlanDay(
        id: id,
        weekday: weekday ?? this.weekday,
        groups: groups ?? this.groups,
        items: items ?? this.items,
        focus: focus == null ? this.focus : focus(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'weekday': weekday,
        'groups': [for (final group in groups) group.name],
        'items': [for (final item in items) item.toJson()],
        'focus': focus,
      };
}

/// A week of training that repeats.
class Plan {
  const Plan({required this.createdAt, required this.days});

  factory Plan.fromJson(Map<String, dynamic> json) => Plan(
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int),
        days: [
          for (final day in json['days'] as List)
            PlanDay.fromJson(day as Map<String, dynamic>),
        ],
      );

  final DateTime createdAt;

  /// In weekday order.
  final List<PlanDay> days;

  PlanDay? dayById(String? id) =>
      days.where((day) => day.id == id).firstOrNull;

  bool trainsOn(int weekday) => days.any((day) => day.weekday == weekday);

  Plan withDays(List<PlanDay> next) => Plan(
        createdAt: createdAt,
        days: [...next]..sort((a, b) => a.weekday.compareTo(b.weekday)),
      );

  Plan withDay(PlanDay changed) => withDays([
        for (final day in days) day.id == changed.id ? changed : day,
      ]);

  Map<String, dynamic> toJson() => {
        'createdAt': createdAt.millisecondsSinceEpoch,
        'days': [for (final day in days) day.toJson()],
      };
}
