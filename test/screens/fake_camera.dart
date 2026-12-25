/// A camera, a photo library and an AI for tests: they show and say what a test
/// wants.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show
        ImagePickerOptions,
        ImagePickerPlatform,
        ImageSource,
        MultiImagePickerOptions;
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import '../helpers.dart';

class FakeCamera extends CameraPlatform {
  FakeCamera(this.scene, {this.problem});

  final CustomPainter scene;

  /// A camera error code, to act out a refused permission.
  final String? problem;

  /// Acts out a camera that shows a picture but does not take one.
  bool stuck = false;

  /// Whether the lens has a flash. An iPhone refuses to turn off one that is
  /// not there.
  bool flash = true;

  static Future<FakeCamera> use(CustomPainter scene, {String? problem}) async {
    final camera = FakeCamera(scene, problem: problem);
    CameraPlatform.instance = camera;
    return camera;
  }

  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
    CameraDescription(
      name: 'front',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 270,
    ),
  ];

  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings mediaSettings,
  ) async {
    if (problem != null) throw CameraException(problem!, null);
    return 1;
  }

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {}

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      Stream.value(
        CameraInitializedEvent(
          cameraId,
          1920,
          1080,
          ExposureMode.auto,
          true,
          FocusMode.auto,
          true,
        ),
      );

  /// Never ends, like the real one.
  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) =>
      StreamController<CameraErrorEvent>().stream;

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();

  @override
  Future<void> lockCaptureOrientation(
    int cameraId,
    DeviceOrientation orientation,
  ) async {}

  @override
  Future<void> setFlashMode(int cameraId, FlashMode mode) async {
    if (!flash) throw PlatformException(code: 'setFlashModeFailed');
  }

  @override
  Future<XFile> takePicture(int cameraId) async {
    if (stuck) throw PlatformException(code: 'IOError');
    return XFile.fromData(await paintedJpeg(scene), mimeType: 'image/jpeg');
  }

  @override
  Widget buildPreview(int cameraId) =>
      CustomPaint(painter: scene, size: Size.infinite);

  @override
  Future<void> dispose(int cameraId) async {}
}

/// The phone's own photo library, from which someone chooses [photos].
class FakeLibrary extends ImagePickerPlatform {
  FakeLibrary(this.photos);

  final List<Uint8List> photos;

  /// An error code, to act out a photo the phone cannot open.
  String? problem;

  /// Holds back the photos until a test completes it.
  Completer<void>? wait;

  Future<List<XFile>> _choose() async {
    await wait?.future;
    if (problem != null) throw PlatformException(code: problem!);
    return [
      for (final photo in photos) XFile.fromData(photo, mimeType: 'image/jpeg'),
    ];
  }

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) => _choose();

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => (await _choose()).firstOrNull;
}

/// Answers without a server.
class FakeApi extends RecognitionApi {
  FakeApi({this.scan, this.review, this.problem})
    : super(
        baseUrl: 'https://test',
        installId: () async => 'test',
        library: library,
      );

  final ScanResult? scan;
  final PhotoReview? review;
  final RecognitionProblem? problem;

  /// Holds back the answer until a test completes it.
  Completer<void>? wait;

  @override
  Future<ScanResult> identify(Uint8List jpeg) async {
    await wait?.future;
    if (problem != null) throw RecognitionException(problem!);
    return scan!;
  }

  @override
  Future<PhotoReview> compare(
    List<PhotoPair> pairs, {
    required int days,
  }) async {
    await wait?.future;
    if (problem != null) throw RecognitionException(problem!);
    return review!;
  }
}

Future<Uint8List> paintedJpeg(
  CustomPainter painter, {
  Size size = const Size(1080, 1920),
}) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final picture = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final data = await picture.toByteData(format: ui.ImageByteFormat.rawRgba);
  return img.encodeJpg(
    img.Image.fromBytes(
      width: picture.width,
      height: picture.height,
      bytes: data!.buffer,
      numChannels: 4,
    ),
    quality: 88,
  );
}

/// A drawing of a lat pulldown in a corner of a gym.
class PulldownScene extends CustomPainter {
  const PulldownScene({this.bright = false});

  /// Almost white, to see whether words on top stay readable.
  final bool bright;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 540, size.height / 960);
    Paint fill(int color) => Paint()..color = Color(color);
    Paint line(int color, double width) => Paint()
      ..color = Color(color)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    void box(
      double l,
      double t,
      double w,
      double h,
      int color, [
      double r = 4,
    ]) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)),
      fill(color),
    );

    // The room.
    canvas
      ..drawRect(
        const Rect.fromLTWH(0, 0, 540, 960),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(540, 700),
            const [Color(0xFF6D7780), Color(0xFF3F474E)],
          ),
      )
      ..drawRect(const Rect.fromLTWH(0, 700, 540, 260), fill(0xFF23272B));
    for (var i = 0; i < 9; i++) {
      canvas.drawLine(
        Offset(270 + (i - 4) * 74, 700),
        Offset(270 + (i - 4) * 190, 960),
        line(0xFF2F3439, 2),
      );
    }
    box(30, 60, 150, 260, 0xFF8E9AA3);
    box(38, 68, 134, 244, 0xFFB9C6CF);

    // The machine.
    canvas.drawOval(const Rect.fromLTWH(110, 720, 350, 60), fill(0x66000000));
    box(330, 190, 22, 560, 0xFF15181B);
    box(424, 190, 22, 560, 0xFF15181B);
    box(200, 176, 260, 24, 0xFF22272C);
    box(180, 744, 290, 18, 0xFF22272C);
    for (var i = 0; i < 15; i++) {
      box(354, 448 + i * 19, 68, 16, i < 5 ? 0xFF8C959D : 0xFF4B535B, 2);
    }
    canvas.drawLine(
      const Offset(388, 200),
      const Offset(388, 448),
      line(0xFFC8D0D6, 3),
    );
    box(214, 158, 34, 34, 0xFF50585F, 17);
    box(372, 158, 34, 34, 0xFF50585F, 17);
    canvas
      ..drawLine(
        const Offset(231, 190),
        const Offset(231, 300),
        line(0xFFC8D0D6, 3),
      )
      ..drawPath(
        Path()
          ..moveTo(116, 336)
          ..lineTo(146, 304)
          ..lineTo(316, 304)
          ..lineTo(346, 336),
        line(0xFFE3E8EB, 9),
      )
      ..drawLine(
        const Offset(116, 336),
        const Offset(130, 321),
        line(0xFF15181B, 13),
      )
      ..drawLine(
        const Offset(346, 336),
        const Offset(332, 321),
        line(0xFF15181B, 13),
      );
    box(236, 560, 16, 190, 0xFF22272C);
    box(166, 590, 130, 26, 0xFFB3261E, 10);
    box(170, 520, 110, 26, 0xFF15181B, 13);
    box(216, 520, 14, 90, 0xFF50585F);

    // Light from the window.
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 540, 960),
      Paint()
        ..shader = ui.Gradient.radial(const Offset(110, 180), 640, const [
          Color(0x33FFFFFF),
          Color(0x00FFFFFF),
        ]),
    );
    if (bright) box(0, 0, 540, 960, 0xD9FFFFFF, 0);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CustomPainter old) => false;
}
