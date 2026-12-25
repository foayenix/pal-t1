import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pal_app/models/photo.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/repositories/progress_repository.dart';
import 'package:pal_app/repositories/settings_repository.dart';
import 'package:pal_app/repositories/workout_repository.dart';
import 'package:pal_app/services/backup/backup_service.dart';
import 'package:pal_app/services/photos/photo_store.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../helpers.dart';

Uint8List _picture({
  int width = 300,
  int height = 400,
  void Function(img.Image)? edit,
}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(200, 90, 40));
  edit?.call(image);
  return img.encodeJpg(image);
}

/// The colours of a photo taken with a newer phone (Display P3).
final _wideColours = base64Decode(
  'AAABpAAAAAAEAAAAbW50clJHQiBYWVogB+oAAQABAAAAAAAAYWNzcAAAAAAAAAAAAAAAAAAA'
  'AAAAAAAAAAAAAAAAAAAAAPbWAAEAAAAA0y0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
  'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJZGVzYwAAAPAAAAAgY3BydAAAARAAAAAkd3RwdAAA'
  'ATQAAAAUclhZWgAAAUgAAAAUZ1hZWgAAAVwAAAAUYlhZWgAAAXAAAAAUclRSQwAAAYQAAAAg'
  'Z1RSQwAAAYQAAAAgYlRSQwAAAYQAAAAgbWx1YwAAAAAAAAABAAAADGVuVVMAAAAEAAAAHABQ'
  'ADNtbHVjAAAAAAAAAAEAAAAMZW5VUwAAAAgAAAAcAE4AbwBuAGVYWVogAAAAAAAA9tYAAQAA'
  'AADTLVhZWiAAAAAAAACD3wAAPb////+7WFlaIAAAAAAAAEq/AACxNwAACrlYWVogAAAAAAAA'
  'KDgAABELAADIuXBhcmEAAAAAAAMAAAACZmYAAPKnAAANWQAAE9AAAApb',
);

/// The colour that a screen shows for the middle of a picture.
Future<List<int>> _shown(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final image = (await codec.getNextFrame()).image;
  final drawing = ui.PictureRecorder();
  ui.Canvas(drawing).drawImage(
    image,
    ui.Offset(-image.width / 2, -image.height / 2),
    ui.Paint(),
  );
  final screen = await drawing.endRecording().toImage(1, 1);
  return (await screen.toByteData())!.buffer.asUint8List(0, 3);
}

void main() {
  late Directory folder;
  late Database db;
  late PhotoStore store;
  late BackupService backup;
  final now = DateTime(2026, 3, 2, 18);

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('pal_test');
    db = await openTestDatabase();
    store = PhotoStore(Directory(p.join(folder.path, 'photos')));
    backup = BackupService(db, store);
  });

  tearDown(() async {
    await db.close();
    await folder.delete(recursive: true);
  });

  group('photos', () {
    test('are made smaller and lose their location', () {
      final bytes = _picture(
        width: 3000,
        height: 4000,
        edit: (image) {
          image.exif.gpsIfd['GPSLatitudeRef'] = 'N';
          image.exif.imageIfd['Make'] = 'Phone';
        },
      );
      expect(img.decodeJpg(bytes)!.exif.isEmpty, isFalse);
      final small = shrinkPhoto(bytes, longest: 1024);
      final decoded = img.decodeJpg(small)!;
      expect(decoded.height, 1024);
      expect(decoded.width, 768);
      expect(decoded.exif.isEmpty, isTrue);
      expect(latin1.decode(small), isNot(contains('Phone')));
    });

    test('are turned upright', () {
      final bytes = _picture(
        width: 400,
        height: 300,
        edit: (image) => image.exif.imageIfd.orientation = 6,
      );
      final upright = img.decodeJpg(shrinkPhoto(bytes, longest: 1024))!;
      expect(upright.width, 300);
      expect(upright.height, 400);
    });

    test('keep their colours', () async {
      Uint8List photo(Uint8List profile) => _picture(
        edit: (image) => image
          ..exif.imageIfd.orientation = 6
          ..iccProfile = img.IccProfile(
            'colours',
            img.IccProfileCompression.none,
            profile,
          ),
      );
      final wide = photo(_wideColours);
      final before = await _shown(wide);
      final after = await _shown(shrinkPhoto(wide, longest: 200));
      for (var i = 0; i < 3; i++) {
        expect(after[i], closeTo(before[i], 4));
      }
      // Without the profile, the same photo looks pale.
      expect((await _shown(_picture())).first, lessThan(before.first - 10));

      // Colours for print do not fit the copy, which is for a screen.
      final forPrint = Uint8List.fromList(_wideColours)
        ..setAll(16, ascii.encode('CMYK'));
      for (final useless in [forPrint, Uint8List(3)]) {
        final copy = shrinkPhoto(photo(useless), longest: 200);
        expect(img.decodeJpg(copy)!.iccProfile, isNull);
      }
    });

    test('a file that is not a picture is refused', () {
      expect(
        () => shrinkPhoto(utf8.encode('not a picture'), longest: 100),
        throwsA(isA<UnreadablePhoto>()),
      );
    });

    test('are stored with a small copy and removed together', () async {
      final name = await store.add(_picture(), pose: Pose.front);
      expect(PhotoStore.isOwnName(name), isTrue);
      expect(await store.file(name).exists(), isTrue);
      expect(await store.small(name).exists(), isTrue);
      await store.remove(name);
      expect(await store.files(), isEmpty);
    });

    test('do not live on as copies in the temporary folder', () async {
      final photo = await store.add(_picture(), pose: Pose.front);
      final cache = p.join(folder.path, 'cache');
      Future<File> put(String name) =>
          File(p.join(cache, name)).create(recursive: true);
      final copies = [
        await put('CAP123.jpg'),
        await put('9f1c/IMG_1.HEIC'),
        await put('share_plus/photo.png'),
        await put('file_picker/pal-backup.zip'),
      ];
      final other = await put('oat_primary/app.prof');

      await store.deleteCopies(Directory(cache));
      for (final copy in copies) {
        expect(copy.existsSync(), isFalse, reason: copy.path);
      }
      expect(other.existsSync(), isTrue);

      // The photos themselves are safe, whatever folder this is called with.
      await store.deleteCopies(folder);
      await store.deleteCopies(store.folder);
      await store.deleteCopies(Directory(p.join(folder.path, 'missing')));
      expect(store.file(photo).existsSync(), isTrue);
      expect(store.small(photo).existsSync(), isTrue);
    });
  });

  group('backup', () {
    Future<void> fill() async {
      await SettingsRepository(db)
          .saveProfile(const Profile(onboarded: true, unit: WeightUnit.lb));
      final file = await store.add(_picture(), pose: Pose.side);
      await ProgressRepository(db)
          .addPhoto(takenAt: now, pose: Pose.side, file: file);
      await ProgressRepository(db).saveWeight(now, 80.5);
      await WorkoutRepository(db).start(
        name: 'Legs',
        planDayId: 'd1',
        now: now,
        exercises: [('leg_press', target(kg: 100))],
      );
    }

    test('brings everything back on an empty phone', () async {
      await fill();
      final file = await backup.create(folder, now);
      expect(p.basename(file.path), 'pal-backup-2026-03-02.zip');

      final otherDb = await openTestDatabase();
      final otherStore = PhotoStore(Directory(p.join(folder.path, 'other')));
      await BackupService(otherDb, otherStore).restore(file);
      expect(
        (await SettingsRepository(otherDb).loadProfile()).unit,
        WeightUnit.lb,
      );
      final photo = (await ProgressRepository(otherDb).photos()).single;
      expect(photo.pose, Pose.side);
      expect(
        await otherStore.file(photo.file).readAsBytes(),
        await store.file(photo.file).readAsBytes(),
      );
      expect(await otherStore.small(photo.file).exists(), isTrue);
      final workout = (await WorkoutRepository(otherDb).active())!;
      expect(workout.exercises.single.sets, hasLength(3));
      await otherDb.close();
    });

    test('replaces what was there, files included', () async {
      await fill();
      final file = await backup.create(folder, now);
      final extra = await store.add(_picture(), pose: Pose.back);
      await ProgressRepository(db)
          .addPhoto(takenAt: now, pose: Pose.back, file: extra);
      await backup.restore(file);
      expect((await ProgressRepository(db).photos()).single.pose, Pose.side);
      expect(await store.file(extra).exists(), isFalse);
    });

    test('a damaged or foreign file changes nothing', () async {
      await fill();
      final before = await store.files();
      final text = File(p.join(folder.path, 'text.zip'));
      await text.writeAsString('hello');
      await expectLater(backup.restore(text), throwsA(isA<BadBackup>()));

      Future<File> zip(String name, Object data) async {
        final file = File(p.join(folder.path, name));
        final encoder = ZipFileEncoder()..create(file.path);
        encoder.addArchiveFile(
          ArchiveFile.string('pal.json', jsonEncode(data)),
        );
        await encoder.close();
        return file;
      }

      for (final data in <Object>[
        {'app': 'other'},
        {'app': 'pal', 'format': 99, 'tables': <String, Object>{}},
        {'app': 'pal', 'format': 1, 'tables': 'broken'},
        {
          'app': 'pal',
          'format': 1,
          'tables': {
            // A set that belongs to no exercise.
            'sets': [
              {
                'id': 1,
                'workout_exercise_id': 7,
                'position': 0,
                'reps': 5,
                'warmup': 0,
              },
            ],
          },
        },
      ]) {
        await expectLater(
          backup.restore(await zip('bad.zip', data)),
          throwsA(isA<BadBackup>()),
        );
      }
      expect(await ProgressRepository(db).photos(), hasLength(1));
      expect((await store.files()).length, before.length);
    });

    test('files with odd names never leave the photo folder', () async {
      final file = File(p.join(folder.path, 'evil.zip'));
      final encoder = ZipFileEncoder()..create(file.path);
      encoder
        ..addArchiveFile(
          ArchiveFile.string(
            'pal.json',
            jsonEncode({
              'app': 'pal',
              'format': 1,
              'tables': <String, Object>{},
            }),
          ),
        )
        ..addArchiveFile(ArchiveFile.string('photos/../../escaped.jpg', 'x'))
        ..addArchiveFile(ArchiveFile.string('photos/run.sh', 'x'))
        ..addArchiveFile(ArchiveFile.string('../1_front.jpg', 'x'));
      await encoder.close();
      await backup.restore(file);
      expect(await store.files(), isEmpty);
      final names = [
        await for (final entry in folder.list(recursive: true))
          p.basename(entry.path),
      ];
      expect(names, isNot(contains('escaped.jpg')));
      expect(names, isNot(contains('run.sh')));
      expect(names, isNot(contains('1_front.jpg')));
    });

    test('delete everything leaves nothing behind', () async {
      await fill();
      await backup.deleteEverything();
      expect((await SettingsRepository(db).loadProfile()).onboarded, isFalse);
      expect(await ProgressRepository(db).photos(), isEmpty);
      expect(await db.query('sets'), isEmpty);
      expect(await store.files(), isEmpty);
    });
  });
}
