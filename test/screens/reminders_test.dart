import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/profile.dart';

import '../helpers.dart';
import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('reminders from the first offer to off', (tester, look) async {
    final phone = FakeReminders();
    final services = await tester.openPal(
      () => demo(
        now: now,
        weeks: 3,
        profile: look.person.copyWith(coach: false),
        reminders: phone,
      ),
    );
    Future<Profile> saved() async =>
        (await tester.runAsync(services.settings.loadProfile))!;
    expect(phone.set, isEmpty);
    expect(phone.asked, isFalse, reason: 'only when the person wants them');

    await tester.reach(find.text('Remind me'));
    await tester.shot('today_reminder_offer');
    await tester.go(find.text('Remind me'));
    expect((await saved()).remindAt, isNotNull);
    expect(phone.set, hasLength(5));
    expect(phone.set.first.at.isAfter(now), isTrue);
    expect(find.text('Next: Thursday at 4:30 PM'), findsOne);
    await tester.shot('reminders');

    await tester.go(find.text('Time'));
    await tester.shot('reminders_time');
    await tester.go(find.text('Cancel'));

    await tester.go(find.text('Remind me').last);
    expect((await saved()).remindAt, isNull);
    expect(phone.set, isEmpty);
    await tester.shot('reminders_off');
    await tester.binding.handlePopRoute();
    await tester.work();
    expect(find.text('Remind me'), findsNothing, reason: 'that was an answer');
  });

  inEveryLook('a phone that blocks reminders', (tester, look) async {
    final phone = FakeReminders()..agrees = false;
    await tester.openPal(
      () => demo(now: now, weeks: 3, profile: look.person, reminders: phone),
    );
    await tester.tap(find.text('You'));
    await tester.work();
    await tester.go(find.text('Training reminders'));
    await tester.go(find.text('Remind me'));
    expect(phone.set, isEmpty);
    await tester.shot('reminders_blocked');
    await tester.go(find.text('Allow notifications'));
    expect(phone.openedSettings, 1);

    // The person allows them there and comes back.
    phone.agrees = true;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.work();
    expect(find.text('Allow notifications'), findsNothing);
    expect(phone.set, hasLength(5));
  });

  inEveryLook('the offer goes away for good', (tester, look) async {
    final phone = FakeReminders();
    final services = await tester.openPal(
      () => demo(
        now: now,
        weeks: 3,
        profile: look.person.copyWith(coach: false),
        reminders: phone,
      ),
    );
    await tester.go(find.text('Not now'));
    expect(find.text('Remind me'), findsNothing);
    final profile = (await tester.runAsync(services.settings.loadProfile))!;
    expect(profile.quiet.keys, {'reminders'});
    expect(phone.asked, isFalse);
  });

  inEveryLook('a tap on a reminder', (tester, look) async {
    final phone = FakeReminders()..asked = true;
    await tester.openPal(
      () => demo(
        now: now,
        weeks: 3,
        profile: look.person.copyWith(remindAt: () => 18 * 60),
        reminders: phone,
      ),
    );
    expect(phone.set.first.at, DateTime(2027, 3, 9, 18));
    await tester.tap(find.text('You'));
    await tester.work();
    await tester.go(find.text('How PAL decides'));
    phone.onTap!();
    await tester.work();
    expect(find.text('How PAL decides'), findsNothing);
    final start = find.textContaining(RegExp('Start workout|Start it today'));
    expect(start, findsOne);

    // Someone who trains is not reminded, and a tap leaves them where they are.
    await tester.go(start);
    expect(phone.set.first.at.day, isNot(9));
    phone.onTap!();
    await tester.work();
    expect(find.byTooltip('Overview'), findsOne);
  });
}
