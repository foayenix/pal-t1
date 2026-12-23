enum Pose {
  front('Front'),
  side('Side'),
  back('Back');

  const Pose(this.label);

  final String label;
}

/// One progress photo. The picture itself is a file in PAL's private folder.
class ProgressPhoto {
  const ProgressPhoto({
    required this.id,
    required this.takenAt,
    required this.pose,
    required this.file,
  });

  final int id;
  final DateTime takenAt;
  final Pose pose;

  /// File name only. The folder can move when the app is updated.
  final String file;
}

class BodyWeight {
  const BodyWeight({required this.id, required this.date, required this.kg});

  final int id;
  final DateTime date;
  final double kg;
}
