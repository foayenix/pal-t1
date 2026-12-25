import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/features/progress/time_lapse.dart';

import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('progress before the first photo', (tester, look) async {
    await tester.openPal(() => demo(now: now, profile: look.person));
    await tester.tap(find.text('Progress'));
    await tester.work();
    await tester.shot('progress_empty');
    for (final tab in ['Lifts', 'Weight', 'Log']) {
      await tester.go(find.text(tab));
      await tester.shot('progress_empty_${tab.toLowerCase()}');
    }
  });

  inEveryLook('a year of progress', (tester, look) async {
    await tester.openPal(
      () => demo(now: now, weeks: 44, photoMonths: 11, profile: look.person),
    );
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    await tester.shot('photos');
    await tester.tap(find.byTooltip('Play all 11 photos'));
    await tester.work(12);
    await tester.shot('photos_playing');
    await tester.tap(find.byType(TimeLapse), warnIfMissed: false);
    await tester.work();
    await tester.scroll(640);
    await tester.shot('photos_2');
    await tester.scroll(900);
    await tester.work(8);
    await tester.shot('photos_3');
    await tester.scroll(-4000);
    for (final tab in ['Lifts', 'Weight', 'Log']) {
      await tester.go(find.text(tab));
      await tester.shot(tab.toLowerCase());
    }
  });
}
