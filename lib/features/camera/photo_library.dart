import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/common.dart';

// Asking for a size makes the phone turn formats such as HEIC into JPEG.
const _longest = 2400.0;
const _quality = 92;

/// Lets the person choose one picture they already have.
Future<Uint8List?> pickFromLibrary(BuildContext context) async {
  final file = await _pick(
    context,
    () => ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: _longest,
      maxHeight: _longest,
      imageQuality: _quality,
      requestFullMetadata: false,
    ),
    problem:
        'Your phone could not open that photo. If it is stored online, '
        'download it first.',
  );
  return file?.readAsBytes();
}

/// Lets the person choose several pictures they already have.
Future<List<XFile>> pickSeveralFromLibrary(
  BuildContext context, {
  required int limit,
}) async =>
    await _pick(
      context,
      () => ImagePicker().pickMultiImage(
        limit: limit,
        maxWidth: _longest,
        maxHeight: _longest,
        imageQuality: _quality,
        requestFullMetadata: false,
      ),
      // One bad photo makes the phone hold back all of them.
      problem:
          'Your phone could not open one of those photos, so none were added. '
          'If it is stored online, download it first, or add them one by one.',
    ) ??
    const [];

/// What [pick] returns, or null with a note that says the [problem].
Future<T?> _pick<T>(
  BuildContext context,
  Future<T?> Function() pick, {
  required String problem,
}) async {
  // It may still say what went wrong the last time.
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  try {
    return await pick();
  } on PlatformException catch (error) {
    // Someone tapped twice. The first window is still open.
    if (const {'already_active', 'multiple_request'}.contains(error.code)) {
      return null;
    }
    if (context.mounted) showNote(context, problem);
    return null;
  }
}

/// When a picture was taken, to the minute, if the file says so.
DateTime? dateTaken(Uint8List bytes) {
  try {
    final exif = img.decodeJpgExif(bytes);
    final text =
        (exif?.exifIfd['DateTimeOriginal'] ?? exif?.imageIfd['DateTime'])
            ?.toString();
    final parts = RegExp(r'^(\d{4}):(\d\d):(\d\d) (\d\d):(\d\d)')
        .firstMatch(text ?? '');
    if (parts == null) return null;
    final [year, month, day, hour, minute] = [
      for (var i = 1; i <= 5; i++) int.parse(parts[i]!),
    ];
    final date = DateTime(year, month, day, hour, minute);
    // Cameras without a clock write zeros, which roll over to another day.
    return year > 1990 && date.month == month && date.day == day ? date : null;
  } on Object {
    // A damaged file can break the reader in any way. It just has no date then.
    return null;
  }
}
