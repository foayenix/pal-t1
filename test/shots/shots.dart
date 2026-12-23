/// Helpers to draw real screens, with real fonts, into PNG files.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A common phone: 390 by 844, sharp enough to read.
const phone = Size(390, 844);

Future<void> loadFonts() async {
  for (final (family, files) in [
    ('Barlow', ['Barlow-400Regular', 'Barlow-500Medium', 'Barlow-600SemiBold', 'Barlow-700Bold']),
    ('BarlowCondensed', ['BarlowCondensed-500Medium', 'BarlowCondensed-600SemiBold', 'BarlowCondensed-700Bold']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync();
  await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
}

extension Shots on WidgetTester {
  void usePhone({double ratio = 1.5, Size size = phone, double text = 1}) {
    view
      ..physicalSize = size * ratio
      ..devicePixelRatio = ratio;
    platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// Writes what is on screen to [name], relative to this folder.
  Future<void> shot(String name) =>
      expectLater(find.byType(View).first, matchesGoldenFile('out/$name.png'));
}

/// Lets real work finish, such as reading files and decoding pictures, and
/// draws the result.
extension RealWork on WidgetTester {
  Future<void> work([int rounds = 5]) async {
    for (var i = 0; i < rounds; i++) {
      await runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await pump(const Duration(milliseconds: 200));
    }
  }

  /// Scrolls until [finder] is in the middle of the screen, where nothing
  /// covers it.
  Future<void> reach(Finder finder) async {
    final list = find.byType(ListView).hitTestable().last;
    for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
      await drag(list, const Offset(0, -300));
      await work(1);
    }
    await Scrollable.ensureVisible(finder.evaluate().first, alignment: .5);
    await work();
  }

  Future<void> reachAndTap(Finder finder) async {
    await reach(finder);
    await tap(finder.first);
    await work();
  }
}
