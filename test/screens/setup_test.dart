import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show SizedBox, TextField;
import 'package:pal_app/models/profile.dart';

import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('from the first question to the plan', (tester, look) async {
    final services = await tester.openPal(
      () => demo(
        now: now,
        onboarded: false,
        profile: Profile(appearance: look.appearance),
      ),
    );
    await tester.shot('welcome');
    await tester.go(find.textContaining('18 or older'));
    await tester.shot('setup_you');
    await tester.enterText(find.byType(TextField), ' Sam ');
    await tester.go(find.text('Kilograms'));
    await tester.go(find.text('Height'));
    await tester.shot('setup_height');
    await tester.go(find.byTooltip('More, One centimetre'));
    await tester.go(find.text('Save'));
    await tester.go(find.text('Weight'));
    await tester.enterText(find.byType(TextField).last, '81.4');
    await tester.go(find.text('Save'));
    await tester.reach(find.text('Height'));
    expect(find.text('176 cm'), findsOne);
    expect(find.text('81.4 kg'), findsOne);
    await tester.shot('setup_you_done');
    await tester.go(find.text('Continue'));
    await tester.shot('setup_goal');
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Regular'));
    await tester.shot('setup_about');
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Home or small gym'));
    await tester.shot('setup_place');
    await tester.go(find.text('A gym'));
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Remind me on these days'));
    await tester.shot('setup_days');
    await tester.go(find.text('Continue'));
    await tester.shot('setup_split');
    await tester.go(find.text('Arms get two days'));
    await tester.go(find.text('My own split'));
    await tester.shot('setup_own_split');
    await tester.go(find.text('Continue'));
    await tester.shot('setup_preview');
    await tester.go(find.text('Use this plan'));
    await tester.shot('today_first');
    expect(find.text('Hi Sam'), findsOne);
    final saved = (await tester.runAsync(services.settings.loadProfile))!;
    expect((saved.name, saved.heightCm), ('Sam', 176));
    expect(saved.remindAt, 17 * 60);
    final weights = (await tester.runAsync(services.progress.weights))!;
    expect(weights.single.kg, closeTo(81.4, .001));

    // The offer to bring old workouts goes away for good.
    expect(find.text('Bring them'), findsOne);
    await tester.go(find.text('Not now'));
    expect(find.text('Bring them'), findsNothing);

    final plan = (await tester.runAsync(services.plans.active))!;
    expect(plan.days, hasLength(4));

    await tester.tap(find.text('Plan'));
    await tester.work();
    await tester.shot('plan');
    await tester.scroll(1200);
    await tester.shot('plan_sets');
    await tester.scroll(-4000);
    await tester.go(find.text('Monday'));
    await tester.shot('plan_day');
    await tester.go(find.textContaining('Compound'));
    await tester.shot('plan_exercise');
  });

  testWidgets('the start only promises a scanner that is there', (
    tester,
  ) async {
    await tester.openPal(() => demo(now: now, onboarded: false));
    expect(find.textContaining('Point at a machine'), findsNothing);
    expect(find.textContaining('Look up a machine'), findsOne);
    await tester.pumpWidget(const SizedBox());
    await tester.openPal(
      () => demo(now: now, onboarded: false, api: FakeApi()),
    );
    expect(find.textContaining('Point at a machine'), findsOne);
  });
}
