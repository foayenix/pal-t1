import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'demo.dart';
import 'pulldown.dart';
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
    final services = await tester.openPal(() => demo(now: now, weeks: 26));

    final days = (await tester.runAsync(services.plans.active))!.days;
    expect(
      quoted(RegExp(r'^    day: "\w+",\n    name: "(.*)",', multiLine: true)),
      [for (final day in days) day.name],
    );
    expect(quoted(RegExp(r'^      "(.*\|.*)",$', multiLine: true)), [
      for (final item in days.expand((day) => day.items))
        '${library.exercise(item.exerciseId)!.compound ? '*' : ''}'
            '${library.exercise(item.exerciseId)!.name}|'
            '${item.sets} × ${item.repMin} to ${item.repMax}',
    ]);
    expect(quoted(RegExp('^    note: "(.*)",', multiLine: true)), [
      for (final day in days) ?day.focus,
    ]);

    final machines = quoted(RegExp(r'^  (\w+): \{$', multiLine: true));
    expect(machines, hasLength(4));
    for (final id in machines) {
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      unawaited(router.push('/equipment/$id'));
      await tester.work(8);
      final block = quoted(
        RegExp('^  $id: \\{(.*?)^  \\},', multiLine: true, dotAll: true),
      ).single;
      final lines = quoted(
        RegExp(
          '^    (?:name|label|exercise|goal|load|why): "(.*)",',
          multiLine: true,
        ),
        block,
      );
      expect(lines.length, greaterThan(2));
      expect(onScreen(tester), containsAll(lines), reason: id);
      router.pop();
      await tester.work();
    }

    await tester.pumpWidget(const SizedBox());
  });

  test('the pin on the website goes where the app says', () async {
    expect(
      File(pulldownFile).readAsStringSync(),
      await pulldown(),
      reason: 'Run flutter test tool/build_website.dart',
    );
  });
}
