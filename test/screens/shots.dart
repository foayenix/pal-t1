/// Goes through the real screens with real fonts, in every look PAL has.
///
/// In a normal test run this checks that everything works and nothing
/// overflows. `flutter test --update-goldens test/screens` also writes a
/// picture of every step to `test/screens/out`.
library;

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/app/pal_root.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/services/pal_services.dart';

import '../helpers.dart';

/// An iPhone with a notch in both themes, and a small phone with text twice as
/// large.
enum Look {
  light(Size(390, 844), 1, AppearanceMode.light),
  dark(Size(390, 844), 1, AppearanceMode.dark),
  large(Size(360, 720), 2, AppearanceMode.light);

  const Look(this.size, this.text, this.appearance);

  final Size size;
  final double text;
  final AppearanceMode appearance;

  Profile get person => gymProfile.copyWith(appearance: appearance);
}

/// A Tuesday, after the date of the privacy text.
final now = DateTime(2027, 3, 9, 17, 30);

void inEveryLook(
  String name,
  Future<void> Function(WidgetTester tester, Look look) body,
) {
  for (final look in Look.values) {
    testWidgets('$name, ${look.name}', (tester) async {
      tester.view
        ..physicalSize = look.size * _ratio
        ..devicePixelRatio = _ratio;
      if (look != Look.large) {
        // The notch, and the bar at the bottom.
        const edges = FakeViewPadding(top: 47 * _ratio, bottom: 34 * _ratio);
        tester.view
          ..padding = edges
          ..viewPadding = edges;
      }
      tester.platformDispatcher.textScaleFactorTestValue = look.text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      _folder = look.name;
      await body(tester, look);
      // Stops every timer the app still has.
      await tester.pumpWidget(const SizedBox());
    });
  }
}

const _ratio = 1.5;
var _folder = '';

Future<void> loadFonts() async {
  // The flutter command sets this.
  final root = Platform.environment['FLUTTER_ROOT'];
  for (final (family, files) in [
    (
      'Barlow',
      [
        'assets/fonts/Barlow-400Regular.ttf',
        'assets/fonts/Barlow-500Medium.ttf',
        'assets/fonts/Barlow-600SemiBold.ttf',
        'assets/fonts/Barlow-700Bold.ttf',
      ],
    ),
    (
      'BarlowCondensed',
      [
        'assets/fonts/BarlowCondensed-500Medium.ttf',
        'assets/fonts/BarlowCondensed-600SemiBold.ttf',
        'assets/fonts/BarlowCondensed-700Bold.ttf',
      ],
    ),
    (
      'MaterialIcons',
      ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'],
    ),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File(file).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

extension Screens on WidgetTester {
  Future<PalServices> openPal(Future<PalServices> Function() make) async {
    final services = (await runAsync(make))!;
    await pumpWidget(PalRoot(open: () async => services));
    await work();
    return services;
  }

  /// Writes what is on screen to a picture, when pictures are asked for.
  Future<void> shot(String name) async {
    _checkTitles(
      binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
    );
    if (!autoUpdateGoldenFiles) return;
    await expectLater(
      find.byType(View).first,
      matchesGoldenFile('out/$_folder/$name.png'),
    );
  }

  /// People who use a screen reader jump from title to title. Flutter easily
  /// joins a title or a drawing with the text around it.
  void _checkTitles(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHeader || data.flagsCollection.isImage) {
      expect(data.label, isNot(contains('\n')), reason: 'Use OneByOne');
    }
    node.visitChildren((child) {
      _checkTitles(child);
      return true;
    });
  }

  /// Lets real work finish, such as reading files and decoding pictures, and
  /// draws the result.
  Future<void> work([int rounds = 5]) async {
    for (var i = 0; i < rounds; i++) {
      await runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await pump(const Duration(milliseconds: 200));
    }
  }

  /// Works until [finder] is there. Fails when that takes too long.
  Future<void> waitFor(Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await work(1);
    }
    expect(finder, findsWidgets);
    await work(3);
  }

  /// Scrolls until [finder] is in the middle of the screen, where nothing
  /// covers it.
  Future<void> reach(Finder finder) async {
    for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
      await drag(
        find.byType(ListView).hitTestable().last,
        const Offset(0, -300),
      );
      await work(1);
    }
    await Scrollable.ensureVisible(finder.evaluate().first, alignment: .5);
    await work(3);
  }

  Future<void> go(Finder finder) async {
    await reach(finder);
    await tap(finder.first);
    await work();
  }

  Future<void> scroll(double distance) async {
    await drag(
      find.byType(Scrollable).hitTestable().first,
      Offset(0, -distance),
    );
    await work();
  }
}
