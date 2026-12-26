import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;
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

/// Brings in photos someone took before PAL. A year of old photos is worth more
/// than one new one.
class ImportButton extends ConsumerStatefulWidget {
  const ImportButton({super.key, required this.first});

  /// Whether there are no photos yet, so that this is a main thing to do.
  final bool first;

  @override
  ConsumerState<ImportButton> createState() => _ImportButtonState();
}

class _ImportButtonState extends ConsumerState<ImportButton> {
  /// Whether the phone still has to hand over the photos. Old ones often have to
  /// be downloaded first.
  bool _waiting = false;

  Future<void> _import() async {
    setState(() => _waiting = true);
    final files = await pickSeveralFromLibrary(context, limit: 24);
    if (!mounted) return;
    setState(() => _waiting = false);
    if (files.isNotEmpty) await _add(files);
  }

  /// Asks for the pose and the date of each photo and saves it.
  Future<void> _add(List<XFile> files) async {
    // The first photo ever replaces the page this button is on. From here on
    // only things that outlive the page count.
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final services = ref.read(servicesProvider);
    final photos = ref.read(photosProvider.notifier);
    var added = 0;
    var unreadable = 0;
    var pose = Pose.front;
    try {
      for (final (i, file) in files.indexed) {
        final bytes = await file.readAsBytes();
        if (!navigator.mounted) return;
        final now = services.now();
        var skip = false;
        final details = await askPhotoDetails(
          navigator.context,
          title: files.length == 1
              ? 'Add this photo'
              : 'Photo ${i + 1} of ${files.length}',
          picture: Image.memory(
            bytes,
            cacheWidth: 480,
            fit: BoxFit.cover,
            errorBuilder: (context, _, _) => ColoredBox(
              color: context.pal.control,
              child: Icon(
                Icons.broken_image_outlined,
                size: 40,
                color: context.pal.soft,
              ),
            ),
          ),
          pose: pose,
          date: _known(dateTaken(bytes), now),
          now: now,
          yes: 'Add photo',
          onSkip: files.length == 1 ? null : () => skip = true,
        );
        if (skip) continue;
        // Someone who closes the question is done with all of them.
        if (details == null) break;
        pose = details.pose;
        try {
          await photos.add(bytes, pose: pose, takenAt: details.date);
          added++;
        } on UnreadablePhoto {
          unreadable++;
        }
      }
    } finally {
      await services.clearCopies();
    }
    if (!messenger.mounted || (added == 0 && unreadable == 0)) return;
    showNoteOn(
      messenger,
      [
        if (added > 0)
          '${added < files.length ? '$added of ' : ''}'
              '${plural(files.length, 'photo')} added. The originals stay in '
              'your photo library.',
        if (unreadable > 0) '${plural(unreadable, 'photo')} could not be read.',
      ].join(' '),
    );
  }

  /// A camera whose clock runs ahead knows no more than one without.
  static DateTime? _known(DateTime? date, DateTime now) =>
      date == null || date.isAfter(now) ? null : date;

  @override
  Widget build(BuildContext context) {
    final onPressed = _waiting ? null : _import;
    final label = Text(
      _waiting ? 'Getting your photos…' : 'Add photos you already have',
    );
    final busy = SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        color: context.pal.soft,
      ),
    );
    return widget.first
        ? ElevatedButton.icon(
            onPressed: onPressed,
            icon: _waiting ? busy : const Icon(Icons.photo_library_outlined),
            label: label,
          )
        : TextButton.icon(
            onPressed: onPressed,
            icon: _waiting ? busy : null,
            label: label,
          );
  }
}

/// Asks which pose a photo shows and when it was taken. Without a [date] the
/// person has to pick one: a wrong date is worse than a tap. With [onSkip] there is
/// a button to leave the photo out.
Future<PhotoDetails?> askPhotoDetails(
  BuildContext context, {
  required String title,
  required Widget picture,
  required Pose pose,
  required DateTime? date,
  required DateTime now,
  required String yes,
  VoidCallback? onSkip,
}) => showPalSheet<PhotoDetails>(
  context,
  title: title,
  builder: (context) => _DetailsForm(
    picture: picture,
    pose: pose,
    date: date,
    now: now,
    yes: yes,
    onSkip: onSkip,
  ),
);

class _DetailsForm extends StatefulWidget {
  const _DetailsForm({
    required this.picture,
    required this.pose,
    required this.date,
    required this.now,
    required this.yes,
    required this.onSkip,
  });

  final Widget picture;
  final Pose pose;
  final DateTime? date;
  final DateTime now;
  final String yes;
  final VoidCallback? onSkip;

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  late Pose _pose = widget.pose;
  late DateTime? _date = widget.date;

  Future<void> _pickDate() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _date ?? widget.now,
      firstDate: DateTime(1990),
      lastDate: widget.now,
      helpText: 'When was it taken?',
      // Larger days lose their second digit on a small phone:
      // https://github.com/flutter/flutter/issues/194657
      builder: (context, child) =>
          MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: child!),
    );
    if (day == null) return;
    final date = DateTime(
      day.year,
      day.month,
      day.day,
      _date?.hour ?? 12,
      _date?.minute ?? 0,
    );
    setState(() => _date = date.isAfter(widget.now) ? widget.now : date);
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
        label: Text(
          _date == null ? 'Pick the day it was taken' : shortDate(_date!),
        ),
      ),
      if (widget.date == null) ...[
        const SizedBox(height: 8),
        Text(
          'This picture does not say when it was taken. Screenshots and '
          'pictures from a chat lose that.',
          textAlign: TextAlign.center,
          style: context.text.bodySmall,
        ),
      ],
      const SizedBox(height: 18),
      FilledButton(
        onPressed: _date == null
            ? null
            : () => Navigator.pop(context, (pose: _pose, date: _date!)),
        child: Text(widget.yes),
      ),
      if (widget.onSkip != null)
        TextButton(
          onPressed: () {
            widget.onSkip!();
            Navigator.pop(context);
          },
          child: const Text('Leave this one out'),
        ),
    ],
  );
}
