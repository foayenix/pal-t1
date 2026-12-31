/// What the person sees while PAL opens: the launch screen, then a page with
/// everything on it.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/app/pal_root.dart';
import 'package:pal_app/services/pal_services.dart';

import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('the first page comes whole, straight after the launch screen', (
    tester,
  ) async {
    tester.binding.resetFirstFrameSent();
    final services = (await tester.runAsync(() => demo(now: now, weeks: 4)))!;
    final opened = Completer<PalServices>();
    await tester.pumpWidget(PalRoot(open: () => opened.future));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.sendFramesToEngine, isFalse);

    opened.complete(services);
    for (var i = 0; i < 200 && !tester.binding.sendFramesToEngine; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    expect(tester.binding.sendFramesToEngine, isTrue);
    await tester.pump();
    expect(find.textContaining('exercises, about'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d kg')), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the launch screen goes away when the data does not open', (
    tester,
  ) async {
    tester.binding.resetFirstFrameSent();
    await tester.pumpWidget(
      PalRoot(open: () async => throw StateError('No storage')),
    );
    await tester.pump();
    expect(tester.takeException(), isStateError);
    expect(tester.binding.sendFramesToEngine, isTrue);
    expect(find.text('PAL could not open your data'), findsOneWidget);
  });
}
