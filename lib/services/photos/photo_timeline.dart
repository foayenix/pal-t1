import '../../core/utils/format.dart';
import '../../models/photo.dart';

/// One month of the year view.
class PhotoMonth {
  const PhotoMonth(this.month, this.photo, {required this.ahead});

  /// The first day of the month.
  final DateTime month;

  /// The last photo of that month, or null.
  final ProgressPhoto? photo;

  /// Still to come.
  final bool ahead;
}

/// Lays photos out over the years, twelve months at a time. A year starts in
/// the month of the first photo, so someone who begins in November does not
/// see ten empty months. After the first year the newest page is the last
/// twelve months, so it is never almost empty.
class PhotoTimeline {
  /// [photos] is newest first.
  PhotoTimeline(this.photos, this.now)
    : _start = photos.isEmpty
          ? DateTime(now.year, now.month)
          : DateTime(photos.last.takenAt.year, photos.last.takenAt.month);

  final List<ProgressPhoto> photos;
  final DateTime now;
  final DateTime _start;

  static int _monthsBetween(DateTime from, DateTime to) =>
      (to.year - from.year) * 12 + to.month - from.month;

  /// How many years there are to look through, the current one included.
  int get years {
    final months = _monthsBetween(_start, now);
    return months < 0 ? 1 : months ~/ 12 + 1;
  }

  /// Whether this year is the last twelve months.
  bool isRecent(int index) => index > 0 && index == years - 1;

  List<PhotoMonth> year(int index, Pose pose) {
    final first = isRecent(index)
        ? DateTime(now.year, now.month - 11)
        : DateTime(_start.year, _start.month + index * 12);
    return [
      for (var i = 0; i < 12; i++)
        _month(DateTime(first.year, first.month + i), pose),
    ];
  }

  PhotoMonth _month(DateTime month, Pose pose) => PhotoMonth(
    month,
    photos
        .where(
          (photo) =>
              photo.pose == pose && _monthsBetween(month, photo.takenAt) == 0,
        )
        .firstOrNull,
    ahead: _monthsBetween(now, month) > 0,
  );
}

/// The photos of one day, one for each pose.
class PhotoDay {
  const PhotoDay(this.date, this.poses);

  final DateTime date;
  final Map<Pose, ProgressPhoto> poses;
}

/// Groups photos by the day they were taken, newest first. The last photo of a
/// pose counts when there are more on one day.
List<PhotoDay> photoDays(List<ProgressPhoto> photos) {
  final days = <DateTime, Map<Pose, ProgressPhoto>>{};
  for (final photo in photos) {
    days
        .putIfAbsent(dayOf(photo.takenAt), () => {})
        .putIfAbsent(photo.pose, () => photo);
  }
  return [for (final entry in days.entries) PhotoDay(entry.key, entry.value)]
    ..sort((a, b) => b.date.compareTo(a.date));
}

/// Which day to compare the newest photos with to judge the plan: the last one
/// at least [apart] days earlier with a pose in common, or else the oldest.
/// Null when no other day shares a pose.
PhotoDay? dayToCompare(List<PhotoDay> days, {required int apart}) {
  if (days.isEmpty) return null;
  final latest = days.first;
  final shared = [
    for (final day in days.skip(1))
      if (day.poses.keys.any(latest.poses.containsKey)) day,
  ];
  return shared
          .where((day) => daysBetween(day.date, latest.date) >= apart)
          .firstOrNull ??
      shared.lastOrNull;
}
