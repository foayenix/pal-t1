/// Makes the pictures for the store listings and the website from the real
/// screens:
///
///     flutter test tool/build_screenshots.dart
///
/// The training data is made up and the progress photos are drawings. Replace
/// that one with photos of someone who agreed to it in writing.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/core/theme/pal_theme.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import '../test/screens/demo.dart';
import '../test/screens/fake_camera.dart';
import '../test/screens/shots.dart';

enum _Store {
  iphone(Size(402, 874), 34, 96, .86),
  android(Size(360, 640), 26, 72, .82);

  const _Store(this.canvas, this.type, this.heading, this.scale);

  final Size canvas;
  final double type;

  /// Room for the heading, without the space around it.
  final double heading;

  /// How big the app is drawn compared with a real phone.
  final double scale;

  double get top => heading + 44;

  /// The app fills what the heading leaves.
  Size get app => Size(canvas.width, (canvas.height - top - 24) / scale);
}

const _pixels = 3.0;

void main() {
  setUpAll(loadFonts);

  // The website puts its own words next to these. The camera's picture fills
  // this height from side to side.
  void bare(
    String file,
    Future<void> Function(WidgetTester tester) open, {
    double height = 851,
  }) {
    testWidgets('website: $file', (tester) async {
      tester.view
        ..physicalSize = Size(390, height) * 2
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await open(tester);
      await tester.runAsync(() async {
        final screen = await _screen(tester);
        File('server/public/img/app-$file.webp')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(
            img.encodeWebP(
              await _pixelsOf(screen),
              lossless: false,
              quality: 88,
            ),
          );
      });
      await tester.pumpWidget(const SizedBox());
    });
  }

  // This height ends below the drawings, before the next title.
  bare('machine', height: 820, (tester) async {
    await tester.openPal(() => demo(now: now, weeks: 26));
    final context = tester.element(find.byType(Scaffold).first);
    unawaited(GoRouter.of(context).push('/equipment/lat_pulldown'));
    await tester.waitFor(find.text('How to do it'));
  });

  Future<void> openProgress(WidgetTester tester, int months) async {
    await FakeCamera.use(const MannequinScene(growth: 1));
    await tester.openPal(
      () => demo(
        now: now,
        weeks: months * 4,
        photoMonths: months,
        api: FakeApi(review: demoReview),
      ),
    );
    await tester.tap(find.text('Progress'));
    await tester.work(10);
  }

  bare('photos', (tester) => openProgress(tester, 11));

  bare('camera', (tester) async {
    await openProgress(tester, 5);
    await tester.go(find.text('Take photos'));
  });

  bare('check-in', (tester) async {
    await openProgress(tester, 5);
    await tester.go(find.textContaining('Compare '));
    await tester.work(8);
    await tester.go(find.text('Let AI fill this in first'));
    await tester.go(find.text('Agree and compare'));
    await tester.waitFor(find.text('See what it means'));
    await tester.go(find.text('See what it means'));
    await tester.work(8);
  });

  for (final store in _Store.values) {
    void picture(
      String file,
      String heading,
      Future<void> Function(WidgetTester tester) open,
    ) {
      testWidgets('${store.name}: $heading', (tester) async {
        tester.view
          ..physicalSize = store.app * _pixels
          ..devicePixelRatio = _pixels;
        addTearDown(tester.view.reset);
        await open(tester);
        await tester.runAsync(() async {
          final bytes = await _compose(store, heading, await _screen(tester));
          File('store/${store.name}/$file.png')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(bytes);
        });
        await tester.pumpWidget(const SizedBox());
      });
    }

    picture('1-today', 'Know what to lift\nbefore you start', (tester) async {
      await tester.openPal(() => demo(now: now, weeks: 26));
    });

    picture('2-scan', 'Point at a machine,\nlearn how to use it', (
      tester,
    ) async {
      await FakeCamera.use(const PulldownScene());
      await tester.openPal(
        () => demo(
          now: now,
          weeks: 6,
          api: FakeApi(
            scan: const ScanResult(ScanMatch.sure, ['lat_pulldown']),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Scan equipment'));
      await tester.work();
      await tester.go(find.text('Agree and scan'));
      await tester.tap(find.bySemanticsLabel('Scan'));
      await tester.waitFor(find.text('Yes, show me how'));
    });

    picture('3-workout', 'It says when to add\nweight, and why', (
      tester,
    ) async {
      await tester.openPal(() => demo(now: now, weeks: 26));
      await tester.tap(find.text('Start workout'));
      await tester.work();
    });

    picture('4-photos', 'See what a year\nof training did', (tester) async {
      await tester.openPal(() => demo(now: now, weeks: 52, photoMonths: 13));
      await tester.tap(find.text('Progress'));
      await tester.work(10);
    });

    picture('5-plan', 'Your days,\nyour split', (tester) async {
      await tester.openPal(() => demo(now: now, weeks: 6));
      await tester.tap(find.text('Plan'));
      await tester.work();
    });
  }
}

/// What the app shows right now, in the full number of pixels.
Future<ui.Image> _screen(WidgetTester tester) {
  final view = tester.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  return layer.toImage(Offset.zero & tester.view.physicalSize);
}

Future<List<int>> _compose(_Store store, String heading, ui.Image app) async {
  const colors = PalColors.dark;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(_pixels);
  canvas.drawRect(
    Offset.zero & store.canvas,
    Paint()..color = colors.background,
  );

  final words = TextPainter(
    text: TextSpan(
      text: heading,
      style: TextStyle(
        fontFamily: 'BarlowCondensed',
        fontWeight: FontWeight.w700,
        fontSize: store.type,
        height: 1.12,
        color: colors.ink,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(minWidth: store.canvas.width, maxWidth: store.canvas.width);
  words.paint(canvas, Offset(0, (store.top - words.height) / 2));

  final size = store.app * store.scale;
  final place = Offset((store.canvas.width - size.width) / 2, store.top) & size;
  canvas
    ..clipRRect(RRect.fromRectAndRadius(place, const Radius.circular(22)))
    ..drawImageRect(
      app,
      Offset.zero & Size(app.width.toDouble(), app.height.toDouble()),
      place,
      Paint()..filterQuality = FilterQuality.high,
    );

  final pixels = store.canvas * _pixels;
  final picture = await recorder.endRecording().toImage(
    pixels.width.round(),
    pixels.height.round(),
  );
  return img.encodePng(await _pixelsOf(picture));
}

/// The stores refuse pictures with transparency, so this leaves it out.
Future<img.Image> _pixelsOf(ui.Image picture) async {
  final data = await picture.toByteData(format: ui.ImageByteFormat.rawRgba);
  return img.Image.fromBytes(
    width: picture.width,
    height: picture.height,
    bytes: data!.buffer,
    numChannels: 4,
  ).convert(numChannels: 3);
}
