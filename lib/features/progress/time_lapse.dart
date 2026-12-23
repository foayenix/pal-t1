import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../models/photo.dart';
import '../../providers/providers.dart';
import 'stored_photo.dart';

/// Shows photos of one pose one after the other, once.
class TimeLapse extends ConsumerStatefulWidget {
  const TimeLapse({super.key, required this.photos, required this.onDone});

  /// Oldest first.
  final List<ProgressPhoto> photos;
  final VoidCallback onDone;

  @override
  ConsumerState<TimeLapse> createState() => _TimeLapseState();
}

class _TimeLapseState extends ConsumerState<TimeLapse> {
  Timer? _next;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  Future<void> _play() async {
    // Loaded first, so the pace is the same for every photo.
    for (final photo in widget.photos) {
      if (!mounted) return;
      await precacheImage(
        StoredPhoto.provider(context, ref, photo),
        context,
        onError: (_, _) {},
      );
    }
    if (!mounted) return;
    _next = Timer.periodic(const Duration(milliseconds: 750), (_) {
      if (_index == widget.photos.length - 1) {
        widget.onDone();
      } else {
        setState(() => _index++);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos[_index];
    return Semantics(
      label: 'Playing your photos',
      child: GestureDetector(
        onTap: widget.onDone,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: photoShape,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  layoutBuilder: (current, previous) => Stack(
                    fit: StackFit.expand,
                    children: [...previous, ?current],
                  ),
                  child: StoredPhoto(photo, key: ValueKey(photo.id)),
                ),
                Positioned(
                  left: 12,
                  bottom: 18,
                  child: PhotoLabel(
                    shortDate(photo.takenAt, now: ref.watch(todayProvider)),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: LayoutBuilder(
                    builder: (context, box) => AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      height: 5,
                      width: box.maxWidth *
                          (_index + 1) /
                          widget.photos.length,
                      color: context.pal.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
