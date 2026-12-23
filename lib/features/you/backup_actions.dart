import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/pal_root.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';
import '../../services/backup/backup_service.dart';

/// Writes everything into one file and lets the person choose where it goes.
Future<void> shareBackup(BuildContext context, WidgetRef ref) async {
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
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/zip')],
        sharePositionOrigin: origin,
      ),
    );
  } finally {
    // The other app has its own copy by now.
    if (await file.exists()) await file.delete();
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
  final picked = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['zip'],
  );
  final path = picked?.path;
  if (path == null || !context.mounted) return;
  try {
    await ref.read(servicesProvider).backup.restore(File(path));
  } on BadBackup catch (error) {
    if (context.mounted) showNote(context, error.message);
    return;
  } on FileSystemException {
    if (context.mounted) {
      showNote(context, 'The file could not be read. Is there enough storage?');
    }
    return;
  }
  if (context.mounted) await PalRoot.restart(context);
}
