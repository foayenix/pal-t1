import 'package:flutter_test/flutter_test.dart';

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
    await tester.go(find.text('Done').last);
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
}
