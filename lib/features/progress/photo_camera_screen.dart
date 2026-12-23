import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/awake.dart';
import '../../core/utils/format.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../models/photo.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../camera/pal_camera.dart';
import 'stored_photo.dart';

/// Takes progress photos without help: lean the phone somewhere, press once,
/// and it takes front, side and back with time to turn in between.
class PhotoCameraScreen extends ConsumerStatefulWidget {
  const PhotoCameraScreen({super.key});

  @override
  ConsumerState<PhotoCameraScreen> createState() => _PhotoCameraScreenState();
}

/// Seconds to turn for the next photo of a series.
const _turnTime = 6;

class _PhotoCameraScreenState extends ConsumerState<PhotoCameraScreen> {
  PalCamera? _camera;
  List<Pose> _wanted = Pose.values;
  final _shots = <Pose, Uint8List>{};

  /// Seconds before the first photo, or 0 when someone else holds the phone.
  int _delay = 10;
  bool _guide = true;
  Timer? _clock;
  int? _count;
  bool _flash = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    keepAwake(true);
    _openCamera();
  }

  @override
  void dispose() {
    keepAwake(false);
    _clock?.cancel();
    _camera?.dispose();
    super.dispose();
  }

  /// The next pose to take, or null when all are done.
  Pose? get _pose =>
      _wanted.where((pose) => !_shots.containsKey(pose)).firstOrNull;

  void _openCamera() => _camera = PalCamera(lens: CameraLensDirection.front)
    ..addListener(_cameraChanged);

  void _cameraChanged() {
    // The app went to the background, or a call came in.
    if (_camera?.status != CameraStatus.ready && _count != null) _stop();
  }

  void _stop() {
    _clock?.cancel();
    if (mounted) setState(() => _count = null);
  }

  void _press() {
    if (_count != null) return _stop();
    _delay == 0 ? unawaited(_take()) : _countDown(_delay);
  }

  void _countDown(int seconds) {
    _clock?.cancel();
    setState(() => _count = seconds);
    _clock = Timer.periodic(const Duration(seconds: 1), (clock) {
      final left = _count! - 1;
      if (left == 0) {
        clock.cancel();
        setState(() => _count = null);
        unawaited(_take());
        return;
      }
      // Can be heard from where the person stands.
      SystemSound.play(SystemSoundType.click).ignore();
      setState(() => _count = left);
    });
  }

  Future<void> _take() async {
    final pose = _pose;
    if (pose == null) return;
    setState(() => _flash = true);
    final bytes = await _camera?.take();
    if (!mounted) return;
    setState(() => _flash = false);
    if (bytes == null) {
      showNote(context, 'The camera did not take a picture. Try again.');
      return;
    }
    unawaited(HapticFeedback.vibrate());
    setState(() => _shots[pose] = bytes);
    if (_pose == null) {
      _camera?.dispose();
      _camera = null;
    } else if (_delay > 0) {
      _countDown(_turnTime);
    }
  }

  void _again(Pose pose) => setState(() {
        _shots.remove(pose);
        _openCamera();
      });

  Future<void> _save() async {
    setState(() => _saving = true);
    final now = ref.read(servicesProvider).now();
    final notifier = ref.read(photosProvider.notifier);
    await Future.wait([
      for (final MapEntry(key: pose, value: bytes) in _shots.entries.toList())
        notifier.add(bytes, pose: pose, takenAt: now).then(
              (_) => _shots.remove(pose),
              onError: (Object _) => null,
            ),
    ]);
    if (!mounted) return;
    if (_shots.isNotEmpty) {
      setState(() => _saving = false);
      showNote(
        context,
        '${plural(_shots.length, 'photo')} could not be saved. Is your phone\'s '
        'storage full?',
      );
      return;
    }
    tapFeedback();
    context.go('/progress');
  }

  Future<void> _leave() async {
    if (_shots.isNotEmpty &&
        !await confirm(
          context,
          title: 'Throw these photos away?',
          text: 'You took ${plural(_shots.length, 'photo')} and did not save '
              '${_shots.length == 1 ? 'it' : 'them'}.',
          yes: 'Throw away',
          danger: true,
        )) {
      return;
    }
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _shots.isEmpty,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && !_saving) unawaited(_leave());
        },
        child: AnnotatedRegion(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: SafeArea(
              child: _camera == null
                  ? _Review(
                      shots: _shots,
                      saving: _saving,
                      onAgain: _again,
                      onSave: _save,
                      onClose: _leave,
                    )
                  : ListenableBuilder(
                      listenable: _camera!,
                      builder: (context, _) => _viewfinder(_camera!),
                    ),
            ),
          ),
        ),
      );

  Widget _viewfinder(PalCamera camera) {
    final pose = _pose!;
    final ready = camera.status == CameraStatus.ready;
    final counting = _count != null;
    final before = (ref.watch(photosProvider).value ?? const <ProgressPhoto>[])
        .where((photo) => photo.pose == pose)
        .firstOrNull;
    final figure = ref.watch(profileProvider.select((p) => p.figure));
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: ready
                      ? 1 / camera.controller!.value.aspectRatio
                      : 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CameraFill(camera: camera, onRetry: camera.start),
                        if (ready && _guide)
                          _Guide(
                            pose: pose,
                            before: before,
                            figure: figure,
                            mirrored:
                                camera.lens == CameraLensDirection.front,
                          ),
                        IgnorePointer(
                          child: AnimatedOpacity(
                            duration: Duration(milliseconds: _flash ? 0 : 350),
                            opacity: _flash ? .9 : 0,
                            child: const ColoredBox(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (counting) _Count(seconds: _count!, pose: pose),
              Positioned(
                left: 12,
                right: 12,
                top: 8,
                child: Row(
                  children: [
                    OnPhotoButton(
                      icon: Icons.close,
                      label: 'Close',
                      onTap: _leave,
                    ),
                    const Spacer(),
                    OnPhotoButton(
                      icon: Icons.accessibility_new,
                      label: _guide ? 'Hide the guide' : 'Show the guide',
                      on: _guide,
                      onTap: () => setState(() => _guide = !_guide),
                    ),
                    const SizedBox(width: 10),
                    OnPhotoButton(
                      icon: Icons.cameraswitch_outlined,
                      label: 'Switch camera',
                      onTap: ready && camera.canSwitch && !counting
                          ? camera.switchLens
                          : null,
                    ),
                  ],
                ),
              ),
              if (ready && !counting)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: OnPhotoText(_hint(pose, before)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Visibility.maintain(
          visible: !counting && _shots.isEmpty,
          child: _SeriesChoice(
            wanted: _wanted,
            onChanged: (poses) => setState(() => _wanted = poses),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CameraAction(
                icon: _delay == 0
                    ? Icons.timer_off_outlined
                    : Icons.timer_outlined,
                label: _delay == 0 ? 'No timer' : '$_delay seconds',
                onTap: counting
                    ? null
                    : () => setState(() => _delay = switch (_delay) {
                          10 => 0,
                          0 => 3,
                          _ => 10,
                        }),
              ),
              counting
                  ? _StopButton(onTap: _press)
                  : Shutter(onTap: ready ? _press : null),
              SizedBox(
                width: 76,
                child: Text(
                  _wanted.length == 1
                      ? pose.label
                      : '${pose.label}\n${_shots.length + 1} of ${_wanted.length}',
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style:
                      context.text.labelMedium?.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _hint(Pose pose, ProgressPhoto? before) {
    if (_shots.isNotEmpty) return _turn(pose);
    if (before != null && _guide) {
      return 'Line up with your photo of '
          '${shortDate(before.takenAt, now: ref.read(todayProvider))}';
    }
    return _delay == 0
        ? 'Head to feet in the picture'
        : 'Lean the phone at hip height and step back until you fit the '
            'outline';
  }
}

String _turn(Pose pose) => switch (pose) {
      Pose.front => 'Face the camera',
      Pose.side => 'Turn to the side',
      Pose.back => 'Turn your back to the camera',
    };

/// The last photo of the pose, see-through, or an outline to stand in.
class _Guide extends StatelessWidget {
  const _Guide({
    required this.pose,
    required this.before,
    required this.figure,
    required this.mirrored,
  });

  final Pose pose;
  final ProgressPhoto? before;
  final BodyFigure figure;

  /// The front camera shows a mirror image, but saves what others see.
  final bool mirrored;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: before != null
            ? Opacity(
                opacity: .38,
                child: Transform.flip(
                  flipX: mirrored,
                  child: StoredPhoto(before!),
                ),
              )
            : pose == Pose.side
                ? null
                : CustomPaint(
                    painter: _OutlinePainter(
                      BodyDrawingsScope.of(context),
                      figure,
                      back: pose == Pose.back,
                    ),
                  ),
      );
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.drawings, this.figure, {required this.back});

  final BodyDrawings drawings;
  final BodyFigure figure;
  final bool back;

  @override
  void paint(Canvas canvas, Size size) {
    // Head and feet stay inside the part that is shown everywhere.
    final box = Rect.fromLTRB(
      size.width * .05,
      size.height * .12,
      size.width * .95,
      size.height * .88,
    );
    final path = drawings
        .outline(figure, box.size, back: back)
        .shift(box.topLeft);
    // The drawing is made of single muscles. A thick line closes the gaps
    // between them, so only the shape of the body is left.
    final gap = size.height * .017;
    void body(double line, [BlendMode mode = BlendMode.srcOver]) {
      for (final style in PaintingStyle.values) {
        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white
            ..style = style
            ..strokeWidth = line
            ..strokeJoin = StrokeJoin.round
            ..blendMode = mode,
        );
      }
    }

    canvas.saveLayer(null, Paint()..color = const Color(0x26FFFFFF));
    body(gap);
    canvas
      ..restore()
      ..saveLayer(null, Paint()..color = const Color(0xCCFFFFFF));
    body(gap + 4);
    body(gap, BlendMode.dstOut);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OutlinePainter old) =>
      old.figure != figure || old.back != back;
}

/// The countdown, big enough to read from across a room.
class _Count extends StatelessWidget {
  const _Count({required this.seconds, required this.pose});

  final int seconds;
  final Pose pose;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Semantics(
          liveRegion: true,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$seconds',
                textScaler: TextScaler.noScaling,
                style: context.text.displayLarge?.copyWith(
                  fontSize: 200,
                  color: Colors.white,
                  shadows: const [Shadow(blurRadius: 24)],
                ),
              ),
              OnPhotoText(_turn(pose)),
            ],
          ),
        ),
      );
}

class _StopButton extends StatelessWidget {
  const _StopButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Stop',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
            ),
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ),
        ),
      );
}

/// All three poses in a row, or just one.
class _SeriesChoice extends StatelessWidget {
  const _SeriesChoice({required this.wanted, required this.onChanged});

  final List<Pose> wanted;
  final ValueChanged<List<Pose>> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _option('All three', Pose.values),
          for (final pose in Pose.values) _option(pose.label, [pose]),
        ],
      );

  Widget _option(String label, List<Pose> poses) {
    final selected =
        poses.length == wanted.length && poses.first == wanted.first;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: TextButton(
        onPressed: () => onChanged(poses),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          foregroundColor: selected ? Colors.black : Colors.white,
          backgroundColor: selected ? Colors.white : null,
        ),
        child: Text(label, textScaler: TextScaler.noScaling),
      ),
    );
  }
}

/// What was taken, before it is saved.
class _Review extends StatelessWidget {
  const _Review({
    required this.shots,
    required this.saving,
    required this.onAgain,
    required this.onSave,
    required this.onClose,
  });

  final Map<Pose, Uint8List> shots;
  final bool saving;
  final ValueChanged<Pose> onAgain;
  final VoidCallback onSave;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final poses = Pose.values.where(shots.containsKey).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(
            children: [
              OnPhotoButton(
                icon: Icons.close,
                label: 'Close',
                onTap: saving ? null : onClose,
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final pose in poses)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: AspectRatio(
                              aspectRatio: 9 / 16,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(
                                  shots[pose]!,
                                  cacheWidth: 720,
                                  fit: BoxFit.cover,
                                  semanticLabel: pose.label,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            pose.label,
                            style: context.text.titleSmall
                                ?.copyWith(color: Colors.white),
                          ),
                          TextButton(
                            onPressed: saving ? null : () => onAgain(pose),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              disabledForegroundColor: Colors.white38,
                              padding: EdgeInsets.zero,
                            ),
                            child: const Text('Retake'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(pagePadding, 0, pagePadding, 12),
          child: FilledButton(
            onPressed: saving ? null : onSave,
            child: Text(saving
                ? 'Saving'
                : 'Save ${plural(poses.length, 'photo')}'),
          ),
        ),
      ],
    );
  }
}
