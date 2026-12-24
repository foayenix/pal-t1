import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';

enum CameraStatus {
  starting,
  ready,

  /// The person said no, or a parent or company does not allow it.
  denied,

  /// No camera, or another app holds it.
  unavailable,
}

/// A camera that lets go when the app is in the background and comes back
/// with it.
class PalCamera extends ChangeNotifier with WidgetsBindingObserver {
  PalCamera({required this.lens}) {
    WidgetsBinding.instance.addObserver(this);
    unawaited(start());
  }

  CameraLensDirection lens;
  CameraStatus status = CameraStatus.starting;
  CameraController? controller;
  bool torch = false;
  bool canSwitch = false;
  bool _gone = false;

  /// Let go because the app went to the background.
  bool _resting = false;

  Future<void> start() async {
    _set(CameraStatus.starting);
    CameraController? next;
    try {
      final cameras = await availableCameras();
      if (_gone) return;
      if (cameras.isEmpty) return _set(CameraStatus.unavailable);
      canSwitch =
          cameras.map((camera) => camera.lensDirection).toSet().length > 1;
      next = CameraController(
        cameras.firstWhere(
          (camera) => camera.lensDirection == lens,
          orElse: () => cameras.first,
        ),
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await next.initialize();
      // PAL stays upright on a phone, so the picture has to as well.
      if (_isPhone) {
        await next.lockCaptureOrientation(DeviceOrientation.portraitUp);
      }
      if (_gone) return await next.dispose();
      lens = next.description.lensDirection;
      controller = next;
      torch = false;
      _set(CameraStatus.ready);
    } on Exception catch (error) {
      unawaited(next?.dispose().catchError((Object _) {}));
      _set(
        error is CameraException && error.code.startsWith('CameraAccess')
            ? CameraStatus.denied
            : CameraStatus.unavailable,
      );
    }
  }

  static bool get _isPhone {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return view.physicalSize.shortestSide / view.devicePixelRatio < 600;
  }

  void _set(CameraStatus next) {
    status = next;
    if (!_gone) notifyListeners();
  }

  Future<void> _release() async {
    final old = controller;
    controller = null;
    _set(CameraStatus.starting);
    await old?.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The permission question also makes the app inactive. Nothing is open yet
    // then, so there is nothing to let go of or to start again.
    if (state == AppLifecycleState.resumed) {
      if (_resting || status == CameraStatus.denied) unawaited(start());
      _resting = false;
    } else if (controller != null) {
      _resting = true;
      unawaited(_release());
    }
  }

  Future<void> switchLens() async {
    lens = lens == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    await _release();
    await start();
  }

  Future<void> toggleTorch() async {
    final camera = controller;
    if (camera == null) return;
    try {
      await camera.setFlashMode(torch ? FlashMode.off : FlashMode.torch);
      torch = !torch;
      notifyListeners();
    } on CameraException {
      // This lens has no light.
    }
  }

  static Future<void> _turnOffFlash(CameraController camera) async {
    try {
      await camera.setFlashMode(FlashMode.off);
    } on CameraException {
      // This lens has none. An iPhone calls that an error.
    }
  }

  /// Takes a picture, or returns null when that did not work.
  Future<Uint8List?> take() async {
    final camera = controller;
    if (camera == null || camera.value.isTakingPicture) return null;
    try {
      if (!torch) await _turnOffFlash(camera);
      final file = await camera.takePicture();
      return await file.readAsBytes();
    } on Exception {
      return null;
    }
  }

  @override
  void dispose() {
    _gone = true;
    WidgetsBinding.instance.removeObserver(this);
    final old = controller;
    controller = null;
    if (old != null) unawaited(old.dispose());
    super.dispose();
  }
}

/// The live picture, filling its box like a photo that is cut to fit.
class CameraFill extends StatelessWidget {
  const CameraFill({
    super.key,
    required this.camera,
    required this.onRetry,
    this.library = false,
  });

  final PalCamera camera;
  final VoidCallback onRetry;

  /// Whether the screen also takes photos from the phone's library.
  final bool library;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: camera,
    builder: (context, _) {
      final controller = camera.controller;
      if (camera.status == CameraStatus.ready && controller != null) {
        final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
        final ratio = controller.value.aspectRatio;
        return ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: 1000 * (wide ? ratio : 1 / ratio),
              height: 1000,
              child: CameraPreview(controller),
            ),
          ),
        );
      }
      if (camera.status == CameraStatus.starting) {
        return const SizedBox.expand();
      }
      final denied = camera.status == CameraStatus.denied;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white70,
                size: 40,
              ),
              const SizedBox(height: 14),
              Text(
                denied
                    ? 'PAL may not use the camera'
                    : 'The camera does not start',
                textAlign: TextAlign.center,
                style: context.text.titleLarge?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  denied
                      ? 'Allow it in your phone\'s settings, under PAL, and '
                            'come back.'
                      : 'Close other apps that use it and try again.',
                  if (library) 'You can also pick a photo you already have.',
                ].join(' '),
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                  minimumSize: const Size(120, 48),
                ),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The big round button that takes the picture.
class Shutter extends StatelessWidget {
  const Shutter({super.key, required this.onTap, this.label = 'Take photo'});

  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null ? .4 : 1,
        child: Container(
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.pal.accent,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Behind words and icons on top of a picture. White stays readable on it when
/// the picture is bright, and its shape shows up on black.
const _behind = Color(0xB3303236);

/// A round icon button that stays readable on top of a picture.
class OnPhotoButton extends StatelessWidget {
  const OnPhotoButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.on = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool on;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    icon: Icon(icon),
    style: IconButton.styleFrom(
      backgroundColor: on ? Colors.white : _behind,
      // White on a white wall still looks like a button.
      side: on ? const BorderSide(color: Colors.black38) : null,
      foregroundColor: on ? Colors.black : Colors.white,
      disabledForegroundColor: Colors.white38,
      disabledBackgroundColor: const Color(0x80303236),
      fixedSize: const Size.square(50),
    ),
  );
}

/// Says what to do, on top of a picture.
class OnPhotoText extends StatelessWidget {
  const OnPhotoText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: _behind,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: context.text.titleMedium?.copyWith(color: Colors.white),
      ),
    ),
  );
}

/// Darkens the bottom of a picture, behind the page's buttons and a bit above.
class ShutterShade extends StatelessWidget {
  const ShutterShade({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: Container(
      height: 54 + MediaQuery.paddingOf(context).bottom,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xA6000000), Color(0xA6000000)],
          stops: [0, .5, 1],
        ),
      ),
    ),
  );
}

/// A choice next to the shutter.
class CameraAction extends StatelessWidget {
  const CameraAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: InkResponse(
      onTap: onTap,
      radius: 44,
      child: SizedBox(
        width: 76,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: _behind,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: onTap == null ? Colors.white38 : Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: context.text.labelSmall?.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    ),
  );
}
