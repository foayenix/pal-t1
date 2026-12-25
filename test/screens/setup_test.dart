import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/profile.dart';

import 'demo.dart';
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
    await tester.shot('setup_goal');
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Regular'));
    await tester.shot('setup_about');
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Home or small gym'));
    await tester.shot('setup_place');
    await tester.go(find.text('A gym'));
    await tester.go(find.text('Continue'));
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
}
