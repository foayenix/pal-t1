import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/reticle.dart';
import '../../models/equipment.dart';
import '../../providers/providers.dart';
import '../../services/photos/photo_store.dart';
import '../../services/vision/recognition_api.dart';
import '../camera/pal_camera.dart';
import '../camera/photo_consent.dart';
import 'equipment_list.dart';

/// Point at a machine and find out what it is.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  PalCamera? _camera;
  Uint8List? _photo;
  ScanResult? _result;
  RecognitionProblem? _problem;
  bool _byHand = false;

  /// Goes up when a scan is cancelled, so a late answer is ignored.
  int _run = 0;

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _shoot() async {
    tapFeedback();
    final bytes = await _camera?.take();
    if (!mounted) return;
    if (bytes == null) {
      showNote(context, 'The camera did not take a picture. Try again.');
      return;
    }
    await _look(bytes);
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, requestFullMetadata: false);
    if (file == null) return;
    await _look(await file.readAsBytes());
  }

  Future<void> _look(Uint8List bytes) async {
    if (!mounted) return;
    final run = ++_run;
    // The camera is not needed while the answer is on screen.
    _camera?.dispose();
    setState(() {
      _camera = null;
      _photo = bytes;
      _result = null;
      _problem = null;
    });
    ScanResult? result;
    RecognitionProblem? problem;
    try {
      result = await ref
          .read(servicesProvider)
          .api
          .identify(await photoForUpload(bytes));
    } on RecognitionException catch (error) {
      problem = error.problem;
    } on UnreadablePhoto {
      problem = RecognitionProblem.failed;
    }
    if (!mounted || run != _run) return;
    if (result != null && result.match == ScanMatch.sure) tapFeedback();
    setState(() {
      _result = result;
      _problem = problem;
    });
  }

  void _again() => setState(() {
        _run++;
        _photo = null;
        _result = null;
        _problem = null;
      });

  Future<void> _open(Equipment equipment) async {
    await ref.read(recentScansProvider.notifier).add(equipment.id);
    if (mounted) context.pushReplacement('/equipment/${equipment.id}');
  }

  Future<void> _choose() async {
    final equipment = await pickEquipment(context);
    if (equipment != null) await _open(equipment);
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.read(servicesProvider).api;
    if (!api.available || _byHand) return _list(explain: !api.available);
    if (!ref.watch(photoConsentProvider(PhotoUse.equipment))) return _ask();
    if (_photo != null && (_result != null || _problem != null)) {
      return _Answer(
        photo: _photo!,
        result: _result,
        problem: _problem,
        onOpen: _open,
        onAgain: _again,
        onChoose: _choose,
        onRetry: () => _look(_photo!),
      );
    }
    if (_photo == null) {
      _camera ??= PalCamera(lens: CameraLensDirection.back);
    }
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _photo == null
            ? _Viewfinder(
                camera: _camera!,
                onShoot: _shoot,
                onPick: _pickPhoto,
                onChoose: _choose,
              )
            : _Looking(photo: _photo!, onCancel: _again),
      ),
    );
  }

  Widget _list({required bool explain}) => Scaffold(
        appBar: AppBar(title: const Text('Choose the equipment')),
        body: EquipmentList(
          onPick: _open,
          header: explain
              ? const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: Remark(
                    'Recognising equipment from a photo is not switched on in '
                    'this version. Everything else works from this list.',
                  ),
                )
              : null,
        ),
      );

  Widget _ask() => Scaffold(
        appBar: AppBar(),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            pagePadding,
            0,
            pagePadding,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: PalMark(
                size: 72,
                corners: context.pal.ink,
                plate: context.pal.accent,
                hole: context.pal.background,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Point at a machine. PAL says what it is and how to use it for '
              'today\'s workout.',
              style: context.text.headlineSmall,
            ),
            const SizedBox(height: 24),
            PhotoConsent(
              use: PhotoUse.equipment,
              onAgree: () {},
              onRefuse: () => setState(() => _byHand = true),
              refuseLabel: 'Choose from a list instead',
            ),
          ],
        ),
      );
}

class _Viewfinder extends StatelessWidget {
  const _Viewfinder({
    required this.camera,
    required this.onShoot,
    required this.onPick,
    required this.onChoose,
  });

  final PalCamera camera;
  final VoidCallback onShoot;
  final VoidCallback onPick;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: camera,
        builder: (context, _) {
          final ready = camera.status == CameraStatus.ready;
          return Stack(
            fit: StackFit.expand,
            children: [
              CameraFill(camera: camera, onRetry: camera.start),
              if (ready) const _Frame(),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          OnPhotoButton(
                            icon: Icons.close,
                            label: 'Close',
                            onTap: () => context.pop(),
                          ),
                          OnPhotoButton(
                            icon: camera.torch
                                ? Icons.flash_on
                                : Icons.flash_off,
                            label: camera.torch ? 'Light off' : 'Light on',
                            on: camera.torch,
                            onTap: ready ? camera.toggleTorch : null,
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (ready)
                      const _OnPhotoText('Get the whole machine in the frame'),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _Side(
                            icon: Icons.photo_library_outlined,
                            label: 'Photos',
                            onTap: onPick,
                          ),
                          Shutter(
                            label: 'Scan',
                            onTap: ready ? onShoot : null,
                          ),
                          _Side(
                            icon: Icons.format_list_bulleted,
                            label: 'By name',
                            onTap: onChoose,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
}

class _Side extends StatelessWidget {
  const _Side({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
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
                    color: Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: context.text.labelSmall
                      ?.copyWith(color: Colors.white, shadows: _shadow),
                ),
              ],
            ),
          ),
        ),
      );
}

const _shadow = [Shadow(blurRadius: 6)];

class _OnPhotoText extends StatelessWidget {
  const _OnPhotoText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: context.text.titleMedium
              ?.copyWith(color: Colors.white, shadows: _shadow),
        ),
      );
}

/// The corners from PAL's mark around what gets scanned.
class _Frame extends StatelessWidget {
  const _Frame({this.sweep});

  /// Where the moving line is, from 0 at the top to 1 at the bottom.
  final Animation<double>? sweep;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          painter: _FramePainter(
            color: context.pal.accent,
            sweep: sweep,
          ),
        ),
      );
}

class _FramePainter extends CustomPainter {
  _FramePainter({required this.color, this.sweep}) : super(repaint: sweep);

  final Color color;
  final Animation<double>? sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      size.width * .09,
      size.height * .15,
      size.width * .91,
      size.height * .7,
    );
    paintCorners(canvas, rect,
        color: color, length: 44, width: 5, radius: 20);
    final at = sweep?.value;
    if (at == null) return;
    final y = rect.top + 14 + (rect.height - 28) * at;
    canvas.drawLine(
      Offset(rect.left + 14, y),
      Offset(rect.right - 14, y),
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.color != color || old.sweep != sweep;
}

/// The photo, while the answer is on its way.
class _Looking extends StatefulWidget {
  const _Looking({required this.photo, required this.onCancel});

  final Uint8List photo;
  final VoidCallback onCancel;

  @override
  State<_Looking> createState() => _LookingState();
}

class _LookingState extends State<_Looking>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // People who asked for less movement get a line that stands still.
    if (MediaQuery.disableAnimationsOf(context)) {
      _move
        ..stop()
        ..value = .5;
    } else if (!_move.isAnimating) {
      unawaited(_move.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            widget.photo,
            fit: BoxFit.cover,
            cacheWidth: 1080,
            color: Colors.black38,
            colorBlendMode: BlendMode.darken,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          _Frame(
            sweep: CurvedAnimation(parent: _move, curve: Curves.easeInOut),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: const _OnPhotoText('Looking at it…'),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: widget.onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.black45,
                        side: const BorderSide(color: Colors.white54),
                        minimumSize: const Size(120, 48),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
}

/// What PAL saw. The person has the last word.
class _Answer extends ConsumerWidget {
  const _Answer({
    required this.photo,
    required this.result,
    required this.problem,
    required this.onOpen,
    required this.onAgain,
    required this.onChoose,
    required this.onRetry,
  });

  final Uint8List photo;
  final ScanResult? result;
  final RecognitionProblem? problem;
  final ValueChanged<Equipment> onOpen;
  final VoidCallback onAgain;
  final VoidCallback onChoose;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final found = [
      for (final id in result?.equipmentIds ?? const <String>[])
        ?library.equipmentById(id),
    ];
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    photo,
                    fit: BoxFit.cover,
                    cacheWidth: 1080,
                    semanticLabel: 'Your photo',
                    errorBuilder: (_, _, _) =>
                        ColoredBox(color: context.pal.control),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: OnPhotoButton(
                          icon: Icons.close,
                          label: 'Close',
                          onTap: () => context.pop(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 6,
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                      pagePadding, 22, pagePadding, 20),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _content(context, found),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, List<Equipment> found) {
    final note = Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Text(
        'AI can be wrong. Check that the name fits before you load weight.',
        textAlign: TextAlign.center,
        style: context.text.bodySmall,
      ),
    );
    List<Widget> message(String title, String text, {VoidCallback? retry}) => [
          Text(title, style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text(text, style: context.text.bodyMedium),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: retry ?? onAgain,
            child: Text(retry == null ? 'Take another photo' : 'Try again'),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: onChoose,
            child: const Text('Choose from the list'),
          ),
        ];

    final problem = this.problem;
    if (problem != null) {
      return switch (problem) {
        RecognitionProblem.limit => message(
            'That is it for today',
            'You reached today\'s limit for scans. The list still works.',
          ),
        RecognitionProblem.offline => message(
            'No connection',
            'Check your internet and try again, or choose it from the list. '
                'The list works without a connection.',
            retry: onRetry,
          ),
        RecognitionProblem.failed => message(
            'That did not work',
            'Try again, or choose it from the list.',
            retry: onRetry,
          ),
      };
    }
    switch (result!.match) {
      case ScanMatch.sure:
        final best = found.first;
        return [
          Text('Looks like', style: context.text.titleSmall?.copyWith(
            color: context.pal.accentText,
          )),
          const SizedBox(height: 2),
          Text(best.name, style: context.text.headlineLarge),
          const SizedBox(height: 6),
          Text(best.looks, style: context.text.bodyMedium),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => onOpen(best),
            child: const Text('Yes, show me how'),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: onChoose,
            child: const Text('No, something else'),
          ),
          note,
        ];
      case ScanMatch.maybe:
        return [
          Text(
            found.length == 1 ? 'Could this be it?' : 'Which one is it?',
            style: context.text.headlineSmall,
          ),
          const SizedBox(height: 14),
          for (final equipment in found)
            ChoiceRow(
              title: equipment.name,
              detail: equipment.looks,
              selected: false,
              trailing: Icon(Icons.chevron_right, color: context.pal.soft),
              onTap: () => onOpen(equipment),
            ),
          const SizedBox(height: 4),
          ElevatedButton(
            onPressed: onChoose,
            child: const Text('Something else'),
          ),
          note,
        ];
      case ScanMatch.other:
        return message(
          'Probably: ${result!.otherName}',
          'PAL has no instructions for this one yet. If something in the list '
              'works the same way, use that.',
        );
      case ScanMatch.none:
        return message(
          'No gym equipment found',
          'Step back until the whole machine is in the frame, and turn on the '
              'light when it is dark.',
        );
    }
  }
}
