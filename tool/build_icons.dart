/// Draws every icon and launch picture of PAL from the mark in
/// lib/core/widgets/reticle.dart. Run it again after a change to the mark:
///
///     flutter test tool/build_icons.dart
library;

import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/core/theme/pal_theme.dart';
import 'package:pal_app/core/widgets/reticle.dart';

const _light = PalColors.light;
const _dark = PalColors.dark;
const _android = 'android/app/src/main/res';
const _ios = 'ios/Runner/Assets.xcassets';

void main() {
  test('Android', () async {
    // The icon has to fit in a circle of 66 on a canvas of 108. The same
    // drawing fits the splash screen, which leaves a little more room.
    final reach =
        sqrt2 * (MarkShape.frame / 2 - MarkShape.radius) +
        MarkShape.radius +
        MarkShape.stroke / 2;
    final unit = 33 / reach;
    _write(
      '$_android/drawable/ic_mark.xml',
      _vector(unit, corners: _dark.ink, plate: _dark.accent),
    );
    _write(
      '$_android/drawable/ic_mark_plain.xml',
      _vector(unit, corners: Colors.white, plate: Colors.white),
    );
    // Android shows a reminder's icon in one colour and leaves no room around
    // it.
    _write(
      '$_android/drawable/ic_notification.xml',
      _vector(unit, corners: Colors.white, plate: Colors.white)
          .replaceFirst('width="108dp"', 'width="24dp"')
          .replaceFirst('height="108dp"', 'height="24dp"')
          .replaceFirst('viewportWidth="108"', 'viewportWidth="52"')
          .replaceFirst('viewportHeight="108"', 'viewportHeight="52"')
          .replaceFirst(
            '    <path',
            '    <group android:translateX="-28" '
                'android:translateY="-28">\n    <path',
          )
          .replaceFirst('</vector>', '    </group>\n</vector>'),
    );
    _write(
      '$_android/drawable/ic_splash.xml',
      _vector(unit, corners: _light.ink, plate: _light.accent),
    );
    _write(
      '$_android/drawable-night/ic_splash.xml',
      _vector(unit, corners: _dark.ink, plate: _dark.accent),
    );

    // Phones before Android 8 show a plain picture.
    for (final (folder, size) in [
      ('mdpi', 48),
      ('hdpi', 72),
      ('xhdpi', 96),
      ('xxhdpi', 144),
      ('xxxhdpi', 192),
    ]) {
      await _picture('$_android/mipmap-$folder/ic_launcher.png', size, size, (
        canvas,
        area,
      ) {
        final tile = area.deflate(size / 24);
        canvas.drawRRect(
          RRect.fromRectAndRadius(tile, Radius.circular(size * .22)),
          Paint()..color = _dark.background,
        );
        _mark(canvas, tile, .64, _dark.ink, _dark.accent);
      });
    }
  });

  test('iPhone', () async {
    const icon = '$_ios/AppIcon.appiconset';
    await _picture('$icon/icon.png', 1024, 1024, (canvas, area) {
      canvas.drawRect(area, Paint()..color = _dark.background);
      _mark(canvas, area, .62, _dark.ink, _dark.accent);
    }, opaque: true);
    // iOS puts its own dark background behind this one, and its own colour
    // over the next.
    await _picture(
      '$icon/icon-dark.png',
      1024,
      1024,
      (canvas, area) => _mark(canvas, area, .62, _dark.ink, _dark.accent),
    );
    await _picture('$icon/icon-tinted.png', 1024, 1024, (canvas, area) {
      canvas.drawRect(area, Paint()..color = Colors.black);
      _mark(canvas, area, .62, Colors.white, const Color(0xFFB4B4B4));
    }, opaque: true);

    for (final (suffix, scale) in [('', 1), ('@2x', 2), ('@3x', 3)]) {
      for (final (name, colors) in [('light', _light), ('dark', _dark)]) {
        await _picture(
          '$_ios/LaunchImage.imageset/launch-$name$suffix.png',
          116 * scale,
          116 * scale,
          (canvas, area) => _mark(canvas, area, 1, colors.ink, colors.accent),
        );
      }
    }
  });

  test('Stores', () async {
    await _picture('store/play-icon.png', 512, 512, (canvas, area) {
      canvas.drawRect(area, Paint()..color = _dark.background);
      _mark(canvas, area, .62, _dark.ink, _dark.accent);
    }, opaque: true);

    final font = FontLoader('BarlowCondensed')
      ..addFont(
        File('assets/fonts/BarlowCondensed-600SemiBold.ttf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await font.load();
    await _picture('store/play-banner.png', 1024, 500, (canvas, area) {
      canvas.drawRect(area, Paint()..color = _dark.background);
      _mark(
        canvas,
        const Rect.fromLTWH(96, 130, 240, 240),
        1,
        _dark.ink,
        _dark.accent,
      );
      final name = TextPainter(
        text: TextSpan(
          text: 'Point\nand Lift',
          style: TextStyle(
            fontFamily: 'BarlowCondensed',
            fontWeight: FontWeight.w600,
            fontSize: 138,
            height: 1,
            color: _dark.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      name.paint(canvas, Offset(420, (area.height - name.height) / 2));
    }, opaque: true);
  });
}

/// The mark in the middle of [area], at [part] of its size.
void _mark(Canvas canvas, Rect area, double part, Color corners, Color plate) {
  final size = area.shortestSide * part;
  canvas
    ..save()
    ..translate(area.center.dx - size / 2, area.center.dy - size / 2);
  MarkPainter(corners: corners, plate: plate).paint(canvas, Size.square(size));
  canvas.restore();
}

Future<void> _picture(
  String path,
  int width,
  int height,
  void Function(Canvas canvas, Rect area) draw, {
  bool opaque = false,
}) async {
  final recorder = ui.PictureRecorder();
  draw(
    Canvas(recorder),
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  final picture = await recorder.endRecording().toImage(width, height);
  final bytes = await picture.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  final pixels = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: bytes!.buffer,
    numChannels: 4,
  );
  // The App Store refuses an icon that has room for transparency.
  final result = opaque ? pixels.convert(numChannels: 3) : pixels;
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(img.encodePng(result, level: 9));
}

void _write(String path, String text) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(text);

/// The mark as an Android drawing, on a canvas of 108.
String _vector(double unit, {required Color corners, required Color plate}) {
  String n(double value) => value.toStringAsFixed(2);
  String color(Color color) =>
      '#${color.toARGB32().toRadixString(16).toUpperCase().substring(2)}';
  const middle = 54.0;
  final near = middle - MarkShape.frame / 2 * unit;
  final far = middle + MarkShape.frame / 2 * unit;
  final arm = MarkShape.arm * unit;
  final r = MarkShape.radius * unit;
  final turn = 'A${n(r)},${n(r)} 0 0 1';
  final frame = [
    'M${n(near)},${n(near + arm)} V${n(near + r)} '
        '$turn ${n(near + r)},${n(near)} H${n(near + arm)}',
    'M${n(far - arm)},${n(near)} H${n(far - r)} '
        '$turn ${n(far)},${n(near + r)} V${n(near + arm)}',
    'M${n(far)},${n(far - arm)} V${n(far - r)} '
        '$turn ${n(far - r)},${n(far)} H${n(far - arm)}',
    'M${n(near + arm)},${n(far)} H${n(near + r)} '
        '$turn ${n(near)},${n(far - r)} V${n(far - arm)}',
  ].join(' ');
  final rings = [
    for (final edge in MarkShape.plate.map((edge) => edge * unit))
      'M${n(middle - edge)},54 '
          'a${n(edge)},${n(edge)} 0 1 0 ${n(edge * 2)},0 '
          'a${n(edge)},${n(edge)} 0 1 0 ${n(-edge * 2)},0 Z',
  ].join(' ');
  return '''
<!-- Made by tool/build_icons.dart. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path
        android:pathData="$frame"
        android:strokeColor="${color(corners)}"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:strokeWidth="${n(MarkShape.stroke * unit)}" />
    <path
        android:fillColor="${color(plate)}"
        android:fillType="evenOdd"
        android:pathData="$rings" />
</vector>
''';
}
