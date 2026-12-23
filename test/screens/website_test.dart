import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/models/check_in.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import '../helpers.dart';
import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

/// The home page quotes the app. When the app changes its mind, the page has
/// to follow.
void main() {
  setUpAll(loadFonts);

  final page = File('server/src/home.ts').readAsStringSync();
  List<String> quoted(RegExp pattern, [String? text]) => [
    for (final match in pattern.allMatches(text ?? page)) match[1]!,
  ];

  Set<String> onScreen(WidgetTester tester) => {
    for (final text in tester.widgetList<Text>(find.byType(Text)))
      ?(text.data ?? text.textSpan?.toPlainText())?.replaceAll('\u00a0', ' '),
  };

  testWidgets('the website shows the plan and the answers of the app', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final services = await tester.openPal(
      () => demo(
        now: now,
        weeks: 26,
        photoMonths: 5,
        api: FakeApi(
          review: const PhotoReview(
            comparable: true,
            tip: '',
            changes: {
              MuscleGroup.chest: Change.more,
              MuscleGroup.back: Change.more,
              MuscleGroup.shoulders: Change.same,
              MuscleGroup.arms: Change.same,
              MuscleGroup.legs: Change.more,
              MuscleGroup.core: Change.unsure,
            },
          ),
        ),
      ),
    );

    final days = (await tester.runAsync(services.plans.active))!.days;
    expect(quoted(RegExp('^    name: "(.*)",', multiLine: true)), [
      for (final day in days) day.name,
    ]);
    expect(quoted(RegExp(r'^      "(.*\|.*)",$', multiLine: true)), [
      for (final item in days.expand((day) => day.items))
        '${library.exercise(item.exerciseId)!.compound ? '*' : ''}'
            '${library.exercise(item.exerciseId)!.name}|'
            '${item.sets} × ${item.repMin} to ${item.repMax}',
    ]);
    expect(quoted(RegExp('^    note: "(.*)",', multiLine: true)), [
      for (final day in days) ?day.focus,
    ]);

    final said = <String>{};
    for (final id in [
      'leg_press',
      'dumbbells',
      'lat_pulldown',
      'squat_rack',
      'seated_row',
    ]) {
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      unawaited(router.push('/equipment/$id'));
      await tester.work(8);
      final texts = onScreen(tester);
      said.addAll(texts);
      final answer = RegExp(
        '^  $id: \\{(.*?)^  \\},',
        multiLine: true,
        dotAll: true,
      );
      for (final block in quoted(answer)) {
        final lines = quoted(
          RegExp('(?:label|exercise|goal|load|why): "(.*)",'),
          block,
        );
        expect(lines.length, greaterThan(2));
        expect(texts, containsAll(lines), reason: id);
      }
      router.pop();
      await tester.work();
    }
    final reasons = quoted(RegExp('why: "(.*)",'));
    expect(reasons, hasLength(7));
    expect(said, containsAll(reasons.toSet()));

    await tester.tap(find.text('Progress'));
    await tester.work(8);
    await tester.go(find.textContaining('Compare '));
    await tester.work(8);
    await tester.go(find.text('Let AI fill this in first'));
    await tester.go(find.text('Agree and compare'));
    await tester.waitFor(find.text('See what it means'));
    await tester.go(find.text('See what it means'));
    await tester.work(8);
    final advice = quoted(RegExp('<blockquote>(.*)</blockquote>', dotAll: true))
        .single;
    expect(
      onScreen(tester),
      containsAll(quoted(RegExp('<(?:h3|strong|p)>([^<]+)</'), advice)),
    );

    await tester.pumpWidget(const SizedBox());
  });
}
