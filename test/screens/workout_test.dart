import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('one whole workout', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 26, profile: look.person),
    );
    await tester.shot('today');
    await tester.tap(find.text('Start workout'));
    await tester.work();
    await tester.shot('workout');
    // Ticking a set off in the table does the same as the big button.
    await tester.go(find.byTooltip('Mark as done'));
    expect(find.text('Rest'), findsOneWidget);
    await tester.go(find.byTooltip('Mark as not done'));
    expect(find.text('Rest'), findsNothing);
    await tester.go(find.text('Done').last);
    expect(find.text('Rest'), findsOneWidget);
    await tester.shot('workout_rest');
    while (find.text('How hard was the last set?').evaluate().isEmpty) {
      if (find.text('Skip').evaluate().isNotEmpty) {
        await tester.go(find.text('Skip'));
      }
      await tester.go(find.text('Done').last);
    }
    await tester.shot('workout_effort');
    await tester.go(find.text('Right'));
    await tester.shot('workout_next');
    await tester.tap(find.byTooltip('Overview'));
    await tester.work();
    await tester.shot('workout_overview');
    await tester.go(find.text('Finish workout'));
    await tester.shot('workout_finish');
    await tester.tap(find.text('Finish'));
    await tester.work();
    await tester.shot('workout_report');
    await tester.scroll(700);
    await tester.shot('workout_report_2');
    await tester.go(find.text('Done').last);
    await tester.shot('today_after');

    expect(await tester.runAsync(services.workouts.active), isNull);
  });

  // It reports such heights for one frame when it closes or opens at a busy
  // moment: https://github.com/flutter/flutter/issues/193343
  inEveryLook('an iPhone keyboard a billion high', (tester, look) async {
    await tester.openPal(() => demo(now: now, weeks: 4, profile: look.person));
    await tester.go(find.text('Start workout'));
    await tester.go(find.byIcon(Icons.edit_outlined));
    final save = find.text('Save').hitTestable();
    final low = tester.getCenter(save).dy;
    tester.view.viewInsets = const FakeViewPadding(bottom: 450);
    await tester.pump();
    expect(tester.getCenter(save).dy, lessThan(low));
    for (final (inset, padding) in [(-1e9, 1e9), (1e9, 0.0)]) {
      tester.view
        ..viewInsets = FakeViewPadding(bottom: inset)
        ..padding = FakeViewPadding(bottom: padding);
      await tester.pump();
      expect(tester.getCenter(save).dy, low);
    }
  });
}
