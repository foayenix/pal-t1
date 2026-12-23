import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../models/photo.dart';
import '../../providers/providers.dart';

/// The shape progress photos are shown in. A little shorter than the photo
/// itself, so it fits on a screen together with something else.
const photoShape = 2 / 3;

/// A progress photo from PAL's own folder.
class StoredPhoto extends ConsumerWidget {
  const StoredPhoto(
    this.photo, {
    super.key,
    this.small = false,
    this.fit = BoxFit.cover,
  });

  final ProgressPhoto photo;
  final bool small;
  final BoxFit fit;

  /// The picture, no bigger than the screen needs it.
  static ImageProvider provider(
    BuildContext context,
    WidgetRef ref,
    ProgressPhoto photo,
  ) =>
      ResizeImage(
        FileImage(ref.read(servicesProvider).photos.file(photo.file)),
        width: (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(1, 1080),
        policy: ResizeImagePolicy.fit,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Image(
        image: small
            ? FileImage(ref.read(servicesProvider).photos.small(photo.file))
            : provider(context, ref, photo),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (context, _, _) => ColoredBox(
          color: context.pal.control,
          child: Icon(Icons.broken_image_outlined, color: context.pal.faint),
        ),
      );
}

/// Words on a dark plate, on top of a photo.
class PhotoLabel extends StatelessWidget {
  const PhotoLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: context.text.labelMedium?.copyWith(color: Colors.white),
        ),
      );
}
