import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pal_app/features/camera/photo_library.dart';
import 'package:pal_app/models/photo.dart';
import 'package:pal_app/services/photos/photo_timeline.dart';

int _id = 0;

ProgressPhoto _photo(DateTime at, [Pose pose = Pose.front]) =>
    ProgressPhoto(id: ++_id, takenAt: at, pose: pose, file: '$_id.jpg');

void main() {
  group('a year of photos', () {
    final photos = [
      _photo(DateTime(2027, 6, 20)),
      _photo(DateTime(2027, 6, 2)),
      _photo(DateTime(2027, 1, 31), Pose.back),
      _photo(DateTime(2026, 5, 30)),
    ]; // newest first
    final timeline = PhotoTimeline(photos, DateTime(2027, 7, 4));

    test('starts in the month of the first photo', () {
      expect(timeline.years, 2);
      final first = timeline.year(0, Pose.front);
      expect(first, hasLength(12));
      expect(first.first.month, DateTime(2026, 5));
      expect(first.last.month, DateTime(2027, 4));
      expect(first.first.photo, photos.last);
      expect(first.skip(1).map((month) => month.photo), everyElement(isNull));
    });

    test('keeps poses apart and shows the newest of a month', () {
      expect(timeline.year(0, Pose.back)[8].photo, photos[2]);
      expect(timeline.year(1, Pose.front)[10].photo, photos.first);
    });

    test('ends with the last twelve months', () {
      expect(timeline.isRecent(0), isFalse);
      expect(timeline.isRecent(1), isTrue);
      final recent = timeline.year(1, Pose.front);
      expect(recent, hasLength(12));
      expect(recent.first.month, DateTime(2026, 8));
      expect(recent.last.month, DateTime(2027, 7));
    });

    test('knows which months of the first year are still to come', () {
      final early = PhotoTimeline([photos.last], DateTime(2026, 7, 4));
      expect(early.years, 1);
      expect(early.isRecent(0), isFalse);
      final first = early.year(0, Pose.front);
      expect(first[2].month, DateTime(2026, 7));
      expect(first[2].ahead, isFalse);
      expect(first[3].ahead, isTrue);
    });
  });

  group('photo days', () {
    test('take the poses of one day together', () {
      final days = photoDays([
        _photo(DateTime(2026, 5, 9, 8, 1), Pose.back),
        _photo(DateTime(2026, 5, 9, 8), Pose.front),
        _photo(DateTime(2026, 3, 1), Pose.front),
      ]);
      expect(days.map((day) => day.date), [
        DateTime(2026, 5, 9),
        DateTime(2026, 3),
      ]);
      expect(days.first.poses.keys, unorderedEquals([Pose.front, Pose.back]));
    });

    List<PhotoDay> on(List<DateTime> dates) =>
        photoDays([for (final date in dates) _photo(date)]);

    test('compare with a day far enough back', () {
      final days = on([
        DateTime(2026, 9, 1),
        DateTime(2026, 8, 1),
        DateTime(2026, 7, 1),
        DateTime(2026, 1, 1),
      ]);
      expect(dayToCompare(days, apart: 56)!.date, DateTime(2026, 7));
    });

    test('or the furthest there is', () {
      final days = on([DateTime(2026, 9, 1), DateTime(2026, 8, 20)]);
      expect(dayToCompare(days, apart: 56)!.date, DateTime(2026, 8, 20));
      expect(dayToCompare(on([DateTime(2026, 9)]), apart: 56), isNull);
    });
  });

  group('the date in a photo file', () {
    Uint8List jpeg(String? date) {
      final image = img.Image(width: 8, height: 8);
      if (date != null) image.exif.exifIfd['DateTimeOriginal'] = date;
      return img.encodeJpg(image);
    }

    test('is read', () {
      expect(
        dateTaken(jpeg('2025:11:03 07:45:10')),
        DateTime(2025, 11, 3, 7, 45),
      );
    });

    test('or missing, empty or broken', () {
      expect(dateTaken(jpeg(null)), isNull);
      expect(dateTaken(jpeg('0000:00:00 00:00:00')), isNull);
      expect(dateTaken(jpeg('yesterday')), isNull);
      expect(dateTaken(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });
}
