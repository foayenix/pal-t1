import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/core/widgets/common.dart';
import 'package:pal_app/core/widgets/plate_bar.dart';
import 'package:pal_app/features/progress/before_after.dart';
import 'package:pal_app/features/progress/stored_photo.dart';

import 'demo.dart';
import 'shots.dart';

/// The windows in which people make PAL fit their day.
void main() {
  setUpAll(loadFonts);

  Finder choice(int index) => find.byType(ChoiceRow).at(index);
  String nameOf(WidgetTester tester, int index) =>
      tester.widget<ChoiceRow>(choice(index)).title;

  /// No digit of the number is behind the buttons next to it.
  void expectWhole(WidgetTester tester) => expect(
    tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable
        .maxScrollExtent,
    0,
  );

  inEveryLook('another exercise during a workout', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 4, profile: look.person),
    );
    Future<List<String>> planned() async => [
      for (final item in (await tester.runAsync(
        services.plans.active,
      ))!.days[1].items)
        item.exerciseId,
    ];
    final old = await planned();

    await tester.go(find.text('Start workout'));
    await tester.go(find.text('Swap'));
    await tester.shot('swap');
    await tester.go(find.text('Change it in my plan too'));
    final other = nameOf(tester, 0);
    await tester.go(choice(0));
    await tester.scroll(-2000);
    expect(find.text(other), findsOne);
    expect(await planned(), hasLength(old.length));
    expect((await planned()).first, isNot(old.first));

    await tester.tap(find.byTooltip('More'));
    await tester.work();
    await tester.shot('workout_menu');
    await tester.tap(find.text('Add an exercise'));
    await tester.work();
    await tester.shot('pick');
    await tester.enterText(find.byType(TextField), 'plank');
    await tester.work();
    await tester.shot('pick_search');
    await tester.tap(find.text('Plank'));
    await tester.work();
    expect(find.text('Plank'), findsOne);
    await tester.shot('workout_hold');
    await tester.go(find.textContaining(RegExp(r'Start \d+ seconds')));
    expect(find.text('Get into position'), findsOne);
    await tester.shot('hold');
    await tester.tap(find.byTooltip('Close'));
    await tester.work();

    await tester.tap(find.byTooltip('More'));
    await tester.work();
    await tester.tap(find.text('Delete this workout'));
    await tester.work();
    await tester.shot('workout_delete');
    await tester.tap(find.text('Delete'));
    await tester.work();
    expect(await tester.runAsync(services.workouts.active), isNull);
  });

  inEveryLook('another workout than planned', (tester, look) async {
    await tester.openPal(() => demo(now: now, weeks: 4, profile: look.person));
    await tester.tap(find.byTooltip('Choose another workout'));
    await tester.work();
    await tester.shot('today_other');
    await tester.go(find.text('Legs + Glutes + Core'));
    await tester.go(find.text('Add warm-up'));
    await tester.reach(find.byType(PlateBar));
    await tester.shot('workout_plates');
    await tester.go(find.byIcon(Icons.edit_outlined));
    await tester.shot('workout_weight');
    await tester.enterText(find.byType(TextField), '102.25');
    await tester.work();
    expectWhole(tester);
    await tester.shot('workout_weight_long');
    // On to the next weight that the plates can make.
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.work();
    expect(find.text('102.5'), findsOne);
    await tester.tap(find.bySemanticsLabel('Less'));
    await tester.tap(find.bySemanticsLabel('Less'));
    await tester.work();
    expect(find.text('97.5'), findsOne);
    await tester.go(find.text('Save'));
    expect(find.text('97.5 kg'), findsOne);
    await tester.go(find.text('reps'));
    await tester.shot('workout_reps');
    await tester.go(find.text('Save'));
    await tester.tap(find.byTooltip('Overview'));
    await tester.work();
    await tester.go(find.text('Finish workout'));
    await tester.shot('workout_leave');
    await tester.go(find.text('Leave'));

    await tester.tap(find.byTooltip('Choose another workout'));
    await tester.work();
    await tester.go(find.text('Open workout'));
    await tester.shot('workout_open');
  });

  inEveryLook('a plan day of your own', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 4, profile: look.person),
    );
    final item = (await tester.runAsync(services.plans.active))!
        .days[1]
        .items
        .first;
    await tester.tap(find.text('Plan'));
    await tester.work();
    await tester.go(find.text('Back + Arms'));
    await tester.tap(find.text('Move to another day'));
    await tester.work();
    await tester.shot('plan_move');
    await tester.go(find.text('Thursday'));
    expect(find.text('Thursday'), findsOne);

    final first = find.descendant(
      of: find.byType(SliverReorderableList),
      matching: find.byType(InkWell),
    );
    await tester.go(first);
    for (final row in ['Sets', 'Most reps', 'Rest']) {
      await tester.go(find.byTooltip('More, $row'));
    }
    await tester.go(find.byTooltip('Less, Fewest reps'));
    await tester.shot('plan_item');
    final changed = (await tester.runAsync(services.plans.active))!.days
        .singleWhere((day) => day.weekday == DateTime.thursday)
        .items
        .first;
    expect(changed.sets, item.sets + 1);
    expect(changed.repMin, item.repMin - 1);
    expect(changed.repMax, item.repMax + 1);
    expect(changed.rest, item.rest + 15);
    await tester.go(find.text('Swap for something else'));
    await tester.shot('plan_swap');
    final other = nameOf(tester, 0);
    await tester.go(choice(0));
    expect(find.text(other), findsOne);
    await tester.go(first);
    await tester.go(find.text('Remove from this day'));
    expect(find.text(other), findsNothing);
    await tester.shot('plan_removed');
    await tester.tap(find.text('Undo'));
    await tester.work();
    expect(find.text(other), findsOne);

    await tester.scroll(4000);
    await tester.go(find.text('Add an exercise'));
    await tester.enterText(find.byType(TextField), 'deadlift');
    await tester.work();
    await tester.tap(find.text('Romanian Deadlift'));
    await tester.work();
    await tester.scroll(-4000);
    await tester.shot('plan_order');
    await tester.go(find.text('Put compound lifts first'));
    expect(find.text('Put compound lifts first'), findsNothing);
  });

  inEveryLook('other photos and a weight', (tester, look) async {
    await tester.openPal(
      () => demo(now: now, weeks: 20, photoMonths: 5, profile: look.person),
    );
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    await tester.go(find.byIcon(Icons.expand_more));
    await tester.work(8);
    await tester.shot('photos_choose');
    Finder label(String date) => find.text(date).last;
    Finder photo(String date) =>
        find.ancestor(of: label(date), matching: find.byType(ClipRRect)).first;
    expect(
      tester.getRect(label('6 Nov 2026')).right,
      lessThan(tester.getRect(photo('6 Nov 2026')).right),
    );
    await tester.go(photo('6 Nov 2026'));
    await tester.go(find.byIcon(Icons.expand_more).at(1));
    await tester.go(photo('6 Dec 2026'));
    await tester.work(8);
    final dates = find.descendant(
      of: find.byType(BeforeAfter),
      matching: find.byType(PhotoLabel),
    );
    expect(
      tester.getRect(dates.first).right,
      lessThan(tester.getRect(dates.last).left),
    );
    await tester.shot('photos_last_year');
    await tester.go(find.textContaining('Compare '));
    await tester.work(8);
    await tester.go(find.byIcon(Icons.expand_more));
    await tester.work(8);
    await tester.shot('compare_choose');
    await tester.tapAt(const Offset(180, 12));
    await tester.work();
    await tester.tap(find.byType(BackButton));
    await tester.work();

    await tester.go(find.text('Weight'));
    await tester.go(find.text('Add today\'s weight'));
    expectWhole(tester);
    await tester.shot('weight_enter');
    await tester.enterText(find.byType(TextField), '81.5');
    await tester.go(find.text('Save'));
    expect(find.textContaining('81.5'), findsWidgets);
    await tester.go(find.byIcon(Icons.close));
    expect(find.text('Weight deleted.'), findsOne);
  });

  inEveryLook('a workout out of the log', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 4, profile: look.person),
    );
    Future<int> count() async =>
        (await tester.runAsync(services.workouts.finished))!.length;
    final before = await count();
    await tester.tap(find.text('Progress'));
    await tester.work();
    await tester.go(find.text('Log'));
    await tester.go(find.text('Arms + Shoulders').first);
    await tester.tap(find.byTooltip('More'));
    await tester.work();
    await tester.tap(find.text('Delete this workout'));
    await tester.work();
    await tester.shot('log_delete');
    await tester.tap(find.text('Delete'));
    await tester.work();
    expect(await count(), before - 1);
  });

  inEveryLook('the other body in the drawings', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 1, profile: look.person),
    );
    final before = look.person.figure;
    await tester.tap(find.text('You'));
    await tester.work();
    await tester.go(find.text('Body drawing'));
    await tester.shot('you_body');
    await tester.go(find.bySemanticsLabel('Female'));
    final after = (await tester.runAsync(services.settings.loadProfile))!;
    expect(after.figure, isNot(before));
  });
}
