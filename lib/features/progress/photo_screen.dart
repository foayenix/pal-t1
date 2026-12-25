import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/photo.dart';
import '../../providers/providers.dart';
import '../camera/pal_camera.dart';
import 'import_photos.dart';
import 'stored_photo.dart';

/// One photo on the whole screen. Swipe for the ones before and after it in
/// the same pose.
class PhotoScreen extends ConsumerStatefulWidget {
  const PhotoScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends ConsumerState<PhotoScreen> {
  PageController? _pages;
  late int _id = widget.id;
  bool _zoomed = false;

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  /// Opens the pages again at one photo, after the order changed.
  void _startAt(int id) {
    if (!mounted) return;
    final old = _pages;
    setState(() {
      _id = id;
      _pages = null;
      _zoomed = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(photosProvider).value ?? const <ProgressPhoto>[];
    final current = all.where((photo) => photo.id == _id).firstOrNull;
    if (current == null) {
      return const Scaffold(backgroundColor: Colors.black);
    }
    // Oldest first, so a swipe to the left goes forward in time.
    final photos = [
      for (final photo in all.reversed)
        if (photo.pose == current.pose) photo,
    ];
    final index = photos.indexWhere((photo) => photo.id == _id);
    final pages = _pages ??= PageController(initialPage: index);
    final today = ref.watch(todayProvider);
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    OnPhotoButton(
                      icon: Icons.close,
                      label: 'Close',
                      onTap: () => context.pop(),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            shortDate(current.takenAt, now: today),
                            style: context.text.titleMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${current.pose.label}, ${index + 1} of '
                            '${photos.length}',
                            style: context.text.bodySmall?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 50),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  key: ObjectKey(pages),
                  controller: pages,
                  physics: _zoomed
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  itemCount: photos.length,
                  onPageChanged: (page) =>
                      setState(() => _id = photos[page].id),
                  itemBuilder: (context, page) => _Zoom(
                    key: ValueKey(photos[page].id),
                    onZoom: (zoomed) => setState(() => _zoomed = zoomed),
                    child: StoredPhoto(photos[page], fit: BoxFit.contain),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Builder(
                      builder: (context) => CameraAction(
                        icon: Icons.ios_share,
                        label: 'Share',
                        onTap: () => _share(context, current),
                      ),
                    ),
                    CameraAction(
                      icon: Icons.edit_calendar_outlined,
                      label: 'Date, pose',
                      onTap: () => _edit(current),
                    ),
                    CameraAction(
                      icon: Icons.delete_outline,
                      label: 'Delete',
                      onTap: () => _delete(current, photos),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _share(BuildContext context, ProgressPhoto photo) async {
    final box = context.findRenderObject()! as RenderBox;
    await SharePlus.instance.share(
      ShareParams(
        title: 'Progress photo',
        files: [XFile(ref.read(servicesProvider).photos.file(photo.file).path)],
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> _edit(ProgressPhoto photo) async {
    final details = await askPhotoDetails(
      context,
      title: 'Date and pose',
      picture: StoredPhoto(photo, small: true),
      pose: photo.pose,
      date: photo.takenAt,
      now: ref.read(servicesProvider).now(),
      yes: 'Save',
    );
    if (details == null) return;
    await ref
        .read(photosProvider.notifier)
        .move(photo, pose: details.pose, takenAt: details.date);
    _startAt(photo.id);
  }

  Future<void> _delete(ProgressPhoto photo, List<ProgressPhoto> photos) async {
    if (!await confirm(
          context,
          title: 'Delete this photo?',
          text:
              'PAL has no copy of it. If it is in a backup you saved, it '
              'stays there.',
          yes: 'Delete',
          danger: true,
        ) ||
        !mounted) {
      return;
    }
    final index = photos.indexOf(photo);
    final notifier = ref.read(photosProvider.notifier);
    if (photos.length == 1) context.pop();
    await notifier.delete(photo);
    if (photos.length > 1) _startAt(photos[index == 0 ? 1 : index - 1].id);
  }
}

class _Zoom extends StatefulWidget {
  const _Zoom({super.key, required this.onZoom, required this.child});

  final ValueChanged<bool> onZoom;
  final Widget child;

  @override
  State<_Zoom> createState() => _ZoomState();
}

class _ZoomState extends State<_Zoom> {
  final _view = TransformationController();
  bool _zoomed = false;

  void _check() {
    final zoomed = _view.value.getMaxScaleOnAxis() > 1.02;
    if (zoomed == _zoomed) return;
    _zoomed = zoomed;
    widget.onZoom(zoomed);
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: _view,
    minScale: 1,
    maxScale: 4,
    onInteractionEnd: (_) => _check(),
    child: widget.child,
  );
}
