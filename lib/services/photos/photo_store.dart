import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../../models/photo.dart';

/// Thrown when a file is not a picture PAL can read.
class UnreadablePhoto implements Exception {
  const UnreadablePhoto();
}

/// Turns a picture upright, makes it smaller and drops everything else in the
/// file but its colours, such as the place it was taken.
Uint8List shrinkPhoto(
  Uint8List bytes, {
  required int longest,
  int quality = 85,
}) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Object {
    // A damaged file can break the decoder in any way.
    decoded = null;
  }
  if (decoded == null) throw const UnreadablePhoto();
  final upright = img.bakeOrientation(decoded);
  final scale = longest / max(upright.width, upright.height);
  final sized = scale >= 1
      ? upright
      : img.copyResize(
          upright,
          width: max(1, (upright.width * scale).round()),
          height: max(1, (upright.height * scale).round()),
          interpolation: img.Interpolation.average,
        );
  sized
    ..exif.clear()
    ..iccProfile = _screenColours(decoded.iccProfile)
    ..textData = null;
  return img.encodeJpg(sized, quality: quality);
}

/// Newer phones take photos in more colours than older screens show, and note
/// that in a profile. Without it, those photos look pale. Profiles for print
/// or for grey pictures do not fit the copy.
img.IccProfile? _screenColours(img.IccProfile? profile) {
  if (profile == null) return null;
  try {
    final kind = latin1.decode(profile.decompressed().sublist(16, 20));
    return kind == 'RGB ' ? profile : null;
  } on Object {
    // A damaged profile is no reason to refuse the photo.
    return null;
  }
}

/// A copy small enough to send for recognition, made off the main thread.
Future<Uint8List> photoForUpload(Uint8List bytes) => compute(_forUpload, bytes);

Uint8List _forUpload(Uint8List bytes) =>
    shrinkPhoto(bytes, longest: 1024, quality: 80);

(Uint8List, Uint8List) _forStorage(Uint8List bytes) {
  final full = shrinkPhoto(bytes, longest: 1600);
  return (full, shrinkPhoto(full, longest: 480, quality: 80));
}

/// Progress photos as files in PAL's own folder, which other apps and the
/// phone's gallery cannot see.
class PhotoStore {
  const PhotoStore(this.folder);

  final Directory folder;

  static const _smallSuffix = '_s.jpg';

  /// File names PAL made itself. Anything else in a backup is ignored.
  static final _ownName = RegExp(r'^[0-9]+_[a-z]+(_s)?\.jpg$');

  static bool isOwnName(String name) => _ownName.hasMatch(name);

  /// The kinds of files [deleteCopies] looks for.
  static const _copies = {
    '.jpg', '.jpeg', '.png', '.heic', '.heif', '.webp', '.gif', //
    '.bmp', '.tif', '.tiff', '.dng', '.avif', '.zip', '.csv',
  };

  File file(String name) => File(p.join(folder.path, name));

  /// A small version for lists.
  File small(String name) => file(name.replaceFirst('.jpg', _smallSuffix));

  /// Saves a photo and returns its file name.
  Future<String> add(Uint8List bytes, {required Pose pose}) async {
    final (full, small) = await compute(_forStorage, bytes);
    await folder.create(recursive: true);
    final name = '${DateTime.now().microsecondsSinceEpoch}_${pose.name}.jpg';
    await file(name).writeAsBytes(full, flush: true);
    await this.small(name).writeAsBytes(small, flush: true);
    return name;
  }

  Future<void> remove(String name) async {
    for (final file in [file(name), small(name)]) {
      if (await file.exists()) await file.delete();
    }
  }

  /// Deletes the copies of photos, backups and old logs that the camera, the pickers and
  /// the share sheet leave in a [temporary] folder of the app. A photo that was
  /// deleted in PAL must not live on there.
  Future<void> deleteCopies(Directory temporary) async {
    // Never the photos themselves, wherever a phone puts its folders.
    if (p.equals(temporary.path, folder.path) ||
        p.isWithin(temporary.path, folder.path)) {
      return;
    }
    try {
      await for (final entry in temporary.list(
        recursive: true,
        followLinks: false,
      )) {
        final kind = p.extension(entry.path).toLowerCase();
        if (entry is! File || !_copies.contains(kind)) continue;
        try {
          await entry.delete();
        } on FileSystemException {
          // Gone already, or in use. The next time gets it.
        }
      }
    } on FileSystemException {
      // There is no such folder yet.
    }
  }

  /// Every photo file, small versions included.
  Future<List<File>> files() async {
    if (!await folder.exists()) return const [];
    return [
      await for (final entry in folder.list())
        if (entry is File && isOwnName(p.basename(entry.path))) entry,
    ];
  }

  /// Deletes every file that does not belong to a photo in [names].
  Future<void> keepOnly(Set<String> names) async {
    final keep = {
      for (final name in names) ...[name, p.basename(small(name).path)],
    };
    for (final file in await files()) {
      if (!keep.contains(p.basename(file.path))) await file.delete();
    }
  }
}
