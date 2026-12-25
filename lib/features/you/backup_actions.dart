import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../app/pal_root.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';
import '../../services/backup/backup_service.dart';

/// Writes everything into one file and lets the person choose where it goes.
Future<void> saveBackup(BuildContext context, WidgetRef ref) async {
  final services = ref.read(servicesProvider);
  // iPads open the share sheet from a point on the screen.
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final File file;
  try {
    file = await services.backup.create(services.cache, services.now());
  } on FileSystemException {
    if (context.mounted) {
      showNote(
        context,
        'The backup could not be written. Free up some storage first.',
      );
    }
    return;
  }
  try {
    final saved = await _saveToFolder(file);
    if (saved == null) {
      await SharePlus.instance.share(
        ShareParams(
          title: 'PAL backup',
          files: [XFile(file.path, mimeType: 'application/zip')],
          sharePositionOrigin: origin,
        ),
      );
    } else if (saved && context.mounted) {
      showNote(context, 'Backup saved.');
    }
  } on Exception {
    if (context.mounted) {
      showNote(
        context,
        'The backup could not be saved there. Try another folder.',
      );
    }
  } finally {
    // The other app has its own copy by now.
    if (await file.exists()) await file.delete();
  }
}

/// Opens Android's window for saving a file, which has the folders of the phone
/// and of online drives. Returns whether the file was saved, or null when there
/// is no such window. On the iPhone the share sheet has "Save to Files".
Future<bool?> _saveToFolder(File file) async {
  if (!FilePicker.supportsSaveFileFromStream) return null;
  try {
    final place = await FilePicker.saveFileFromStream(
      fileName: p.basename(file.path),
      mimeType: 'application/zip',
      data: file.openRead().map(Uint8List.fromList),
    );
    return place != null;
  } on PlatformException catch (error) {
    if (error.code == 'explorer_not_found') return null;
    rethrow;
  }
}

/// Replaces everything with a backup the person picks.
Future<void> restoreBackup(
  BuildContext context,
  WidgetRef ref, {
  required bool ask,
}) async {
  if (ask &&
      !await confirm(
        context,
        title: 'Restore a backup?',
        text:
            'Everything in PAL on this phone is replaced by the backup. To '
            'keep what is here, save a backup of it first.',
        yes: 'Choose a file',
        danger: true,
      )) {
    return;
  }
  final PlatformFile? picked;
  try {
    picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
  } on PlatformException {
    if (context.mounted) showNote(context, 'The file could not be opened.');
    return;
  }
  final path = picked?.path;
  if (path == null || !context.mounted) return;
  final services = ref.read(servicesProvider);
  try {
    await services.backup.restore(File(path));
  } on BadBackup catch (error) {
    if (context.mounted) showNote(context, error.message);
    return;
  } on FileSystemException {
    if (context.mounted) {
      showNote(context, 'The file could not be read. Is there enough storage?');
    }
    return;
  } finally {
    // The picked file is a copy too, with every photo in it.
    await services.clearCopies();
  }
  if (context.mounted) await PalRoot.restart(context);
}
