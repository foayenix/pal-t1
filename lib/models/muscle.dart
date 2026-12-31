/// The body areas a person picks when they decide what a day trains.
enum MuscleGroup {
  chest('Chest'),
  back('Back'),
  shoulders('Shoulders'),
  arms('Arms'),
  legs('Legs'),
  glutes('Glutes'),
  core('Core');

  const MuscleGroup(this.label);

  final String label;

  /// "Your arms look", but "your chest looks".
  bool get isPlural => label.endsWith('s');

  static MuscleGroup? byName(String name) =>
      values.where((group) => group.name == name).firstOrNull;

  List<Muscle> get muscles =>
      Muscle.values.where((muscle) => muscle.group == this).toList();
}

/// The muscles PAL counts sets for.
///
/// [share] is how much of its group's work a muscle gets when a plan is built:
/// 1 for a muscle the group is trained for, less for one that already gets
/// most of its work from the others.
enum Muscle {
  chest('chest', 'Chest', MuscleGroup.chest, 1),
  frontDelts('front_delts', 'Front shoulders', MuscleGroup.shoulders, .6),
  sideDelts('side_delts', 'Side shoulders', MuscleGroup.shoulders, 1),
  rearDelts('rear_delts', 'Rear shoulders', MuscleGroup.shoulders, .7),
  lats('lats', 'Lats', MuscleGroup.back, 1),
  upperBack('upper_back', 'Upper back', MuscleGroup.back, 1),
  traps('traps', 'Traps', MuscleGroup.back, .3),
  lowerBack('lower_back', 'Lower back', MuscleGroup.back, .3),
  biceps('biceps', 'Biceps', MuscleGroup.arms, 1),
  triceps('triceps', 'Triceps', MuscleGroup.arms, 1),
  forearms('forearms', 'Forearms', MuscleGroup.arms, .2),
  quads('quads', 'Quads', MuscleGroup.legs, 1),
  hamstrings('hamstrings', 'Hamstrings', MuscleGroup.legs, 1),
  calves('calves', 'Calves', MuscleGroup.legs, .6),
  adductors('adductors', 'Inner thighs', MuscleGroup.legs, .2),
  glutes('glutes', 'Glutes', MuscleGroup.glutes, 1),
  abductors('abductors', 'Outer hips', MuscleGroup.glutes, .4),
  abs('abs', 'Abs', MuscleGroup.core, 1),
  obliques('obliques', 'Obliques', MuscleGroup.core, .4);

  const Muscle(this.id, this.label, this.group, this.share);

  final String id;
  final String label;
  final MuscleGroup group;
  final double share;

  static final Map<String, Muscle> _byId = {
    for (final muscle in values) muscle.id: muscle,
  };

  static Muscle? byId(String id) => _byId[id];
}
