import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/photo.dart';
import '../../providers/providers.dart';
import '../../services/photos/photo_store.dart';
import '../camera/photo_library.dart';
import 'stored_photo.dart';

typedef PhotoDetails = ({Pose pose, DateTime date});

/// Brings in photos someone took before PAL. Asks for the pose and the date of
/// each one, because a year of old photos is worth more than one new one.
Future<void> importPhotos(BuildContext context, WidgetRef ref) async {
  final files = await pickSeveralFromLibrary(limit: 24);
  var added = 0;
  var unreadable = 0;
  Pose pose = Pose.front;
  for (final (i, file) in files.indexed) {
    final bytes = await file.readAsBytes();
    if (!context.mounted) return;
    final now = ref.read(servicesProvider).now();
    final details = await askPhotoDetails(
      context,
      title: files.length == 1
          ? 'Add this photo'
          : 'Photo ${i + 1} of ${files.length}',
      picture: Image.memory(
        bytes,
        cacheWidth: 480,
        fit: BoxFit.cover,
        errorBuilder: (context, _, _) =>
            ColoredBox(color: context.pal.control),
      ),
      pose: pose,
      date: dateTaken(bytes) ?? now,
      now: now,
      yes: 'Add photo',
      no: files.length == 1 ? null : 'Leave this one out',
    );
    if (details == null) continue;
    pose = details.pose;
    try {
      await ref
          .read(photosProvider.notifier)
          .add(bytes, pose: details.pose, takenAt: details.date);
      added++;
    } on UnreadablePhoto {
      unreadable++;
    }
  }
  if (!context.mounted || (added == 0 && unreadable == 0)) return;
  showNote(
    context,
    unreadable == 0
        ? '${plural(added, 'photo')} added. The originals stay in your photo '
            'library.'
        : '${plural(unreadable, 'photo')} could not be read.',
  );
}

/// Asks which pose a photo shows and when it was taken.
Future<PhotoDetails?> askPhotoDetails(
  BuildContext context, {
  required String title,
  required Widget picture,
  required Pose pose,
  required DateTime date,
  required DateTime now,
  required String yes,
  String? no,
}) =>
    showPalSheet<PhotoDetails>(
      context,
      title: title,
      builder: (context) => _DetailsForm(
        picture: picture,
        pose: pose,
        date: date,
        now: now,
        yes: yes,
        no: no,
      ),
    );

class _DetailsForm extends StatefulWidget {
  const _DetailsForm({
    required this.picture,
    required this.pose,
    required this.date,
    required this.now,
    required this.yes,
    required this.no,
  });

  final Widget picture;
  final Pose pose;
  final DateTime date;
  final DateTime now;
  final String yes;
  final String? no;

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  late Pose _pose = widget.pose;
  late DateTime _date =
      widget.date.isAfter(widget.now) ? widget.now : widget.date;

  Future<void> _pickDate() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1990),
      lastDate: widget.now,
      helpText: 'When was it taken?',
    );
    if (day == null) return;
    setState(() => _date =
        DateTime(day.year, day.month, day.day, _date.hour, _date.minute));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox(
              height: 240,
              child: AspectRatio(
                aspectRatio: photoShape,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: widget.picture,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Segmented(
            values: Pose.values,
            selected: _pose,
            label: (pose) => pose.label,
            onChanged: (pose) => setState(() => _pose = pose),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_outlined, size: 20),
            label: Text(shortDate(_date)),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.pop(context, (pose: _pose, date: _date)),
            child: Text(widget.yes),
          ),
          if (widget.no != null)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(widget.no!),
            ),
        ],
      );
}
