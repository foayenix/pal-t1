import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pal_app/features/progress/before_after.dart';

import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('one photo', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, photoMonths: 3, profile: look.person),
    );
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    final photos = (await tester.runAsync(services.progress.photos))!;
    tester
        .element(find.text('Lifts'))
        .push('/progress/photo/${photos.first.id}');
    await tester.work(8);
    await tester.shot('photo');
    await tester.tap(find.text('Date, pose'));
    await tester.work(12);
    await tester.shot('photo_details');
    await tester.go(find.text('Side'));
    await tester.go(find.text('Save'));
    await tester.tap(find.text('Delete'));
    await tester.work();
    await tester.shot('photo_delete');
    await tester.tap(find.text('Delete').last);
    await tester.work();
    expect(
      await tester.runAsync(services.progress.photos),
      hasLength(photos.length - 1),
    );
  });

  inEveryLook('photos that did not come along', (tester, look) async {
    final services = await tester.openPal(() async {
      final services = await demo(
        now: now,
        photoMonths: 3,
        profile: look.person,
      );
      // What a new Android phone holds after Google's own restore.
      await services.photos.folder.delete(recursive: true);
      return services;
    });
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    await tester.shot('photos_lost');
    expect(find.byType(BeforeAfter), findsNothing);
    await tester.tap(find.text('Forget them'));
    await tester.work();
    await tester.tap(find.text('Forget'));
    await tester.work(8);
    expect(find.text('Forget them'), findsNothing);
    await tester.reach(find.text('Take your first photos'));
    expect(await tester.runAsync(services.progress.photos), isEmpty);
  });
}
