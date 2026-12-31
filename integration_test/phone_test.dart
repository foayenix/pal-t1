/// Uses PAL like a person would on their first day, with the phone's own
/// database, files, keyboard and share sheet. `tool/walk_iphone.sh` runs it on
/// a simulated iPhone and takes the pictures.
///
/// Not for a phone that someone trains with: Flutter deletes the app after a
/// test like this, with everything in it.
library;

import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/app/pal_root.dart';
import 'package:pal_app/services/pal_services.dart';
import 'package:pal_app/services/reminders/reminder_plan.dart';
import 'package:pal_app/services/reminders/reminders.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the phone keeps and shows reminders', (tester) async {
    final phone = PhoneReminders();
    expect(await phone.allowed(), isFalse, reason: 'nobody was asked yet');
    // Only a person can answer the usual question. An iPhone also has a quiet
    // permission, which it gives without asking.
    await FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()!
        .requestPermissions(alert: true, provisional: true);
    Reminder reminder(String title, Duration wait) => Reminder(
      at: DateTime.now().add(wait),
      title: title,
      text: 'From the test',
    );
    await phone.replace([reminder('Old', const Duration(hours: 1))]);
    expect(await phone.waiting(), ['Old']);
    await phone.replace([
      reminder('Too late', const Duration(minutes: -1)),
      reminder('Soon', const Duration(seconds: 3)),
      reminder('Later', const Duration(days: 2)),
    ]);
    expect(await phone.waiting(), unorderedEquals(['Soon', 'Later']));
    for (var i = 0; i < 100 && (await phone.shown()).isEmpty; i++) {
      await tester.wait();
    }
    expect(await phone.shown(), ['Soon']);
    expect(await phone.waiting(), ['Later']);
    await phone.replace(const []);
    expect(await phone.waiting(), isEmpty);
    expect(await phone.shown(), isEmpty);
  }, skip: !Platform.isIOS);

  testWidgets('the first day with PAL', (tester) async {
    await firstDay(tester, PalServices.open);
    final support = await getApplicationSupportDirectory();
    expect(File(p.join(support.path, 'pal.db')).existsSync(), isTrue);
    // Last, because only a person can close the phone's own windows.
    await tester.go(find.text('You'));
    await tester.go(find.text('Save a backup'));
    await tester.picture('backup');
  });
}

Future<void> firstDay(
  WidgetTester tester,
  Future<PalServices> Function() open,
) async {
  await tester.pumpWidget(PalRoot(key: UniqueKey(), open: open));
  await tester.see(find.text('Point and Lift'));
  await tester.picture('welcome');

  await tester.go(find.textContaining('18 or older'));
  await tester.enterText(find.byType(TextField), 'Sam');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.go(find.text('Height'));
  await tester.go(find.text('Save'));
  await tester.picture('you');
  await tester.go(find.text('Continue'));
  await tester.go(find.text('Continue'));
  await tester.go(find.text('Regular'));
  await tester.go(find.text('Continue'));
  await tester.go(find.text('A gym'));
  await tester.go(find.text('Continue'));
  await tester.go(find.text('Continue'));
  await tester.go(find.text('Arms get two days'));
  await tester.picture('split');
  await tester.go(find.text('Continue'));
  await tester.go(find.text('Use this plan'));
  final start = find.textContaining(RegExp('Start workout|Start it today'));
  await tester.see(start);
  await tester.see(find.text('Hi Sam'));
  await tester.picture('today');

  await tester.go(start);
  await tester.go(find.text('Choose a weight'));
  final weight = find.byType(TextField);
  await tester.go(weight);
  await tester.picture('weight');
  await tester.enterText(weight, '40');
  await tester.go(find.text('Save'));
  await tester.go(find.text('Done').last);
  await tester.see(find.text('Rest'));
  await tester.picture('rest');
  await tester.go(find.byTooltip('Overview'));
  await tester.go(find.text('Finish workout'));
  await tester.go(find.text('Finish'));
  await tester.see(find.text('set'));
  await tester.picture('report');
  await tester.go(find.text('Done').last);

  // Opened again from what is stored, PAL knows the plan and the workout.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(PalRoot(key: UniqueKey(), open: open));
  await tester.go(find.text('Progress'));
  await tester.picture('progress');
  await tester.go(find.text('Take photos'));
  await tester.picture('photo_camera');
  await tester.go(find.byTooltip('Close'));

  await tester.go(find.bySemanticsLabel('Scan equipment'));
  final agree = find.text('Agree and scan');
  if (agree.evaluate().isNotEmpty) {
    await tester.go(agree);
    await tester.picture('scan_camera');
    await tester.go(find.text('By name'));
  }
  await tester.go(find.text('Lat pulldown'));
  await tester.picture('machine');
  await tester.go(find.byTooltip('Back'));
}

extension Hands on WidgetTester {
  /// Lets the phone work for a moment, then draws the result.
  Future<void> wait([int milliseconds = 200]) async {
    await runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await pump(Duration(milliseconds: milliseconds));
  }

  /// Waits for something to appear, and scrolls down for it after a while.
  Future<void> see(Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await wait(100);
      final list = find.byType(ListView).hitTestable();
      if (i > 20 && list.evaluate().isNotEmpty) {
        await drag(list.last, const Offset(0, -300));
      }
    }
    expect(finder, findsWidgets);
  }

  Future<void> go(Finder finder) async {
    await see(finder);
    await ensureVisible(finder.first);
    await wait();
    await tap(finder.first);
    for (var i = 0; i < 5; i++) {
      await wait();
    }
  }

  /// Asks `tool/walk_iphone.sh` for a picture and stands still until it is
  /// there. A simulated iPhone sees the files of its Mac.
  Future<void> picture(String name) async {
    const folder = String.fromEnvironment('PICTURES');
    final file = File('$folder/$name.png');
    if (file.existsSync()) file.deleteSync();
    await wait(700);
    debugPrint('PICTURE $name');
    for (var i = 0; i < 100 && folder.isNotEmpty; i++) {
      await wait();
      if (file.existsSync()) return;
    }
  }
}
