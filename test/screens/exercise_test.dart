import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('exercises and their history', (tester, look) async {
    await tester.openPal(() => demo(now: now, weeks: 26, profile: look.person));
    for (final (id, picture) in [
      ('barbell_row', 'exercise'),
      ('pull_up', 'exercise_own_weight'),
      ('barbell_back_squat', 'exercise_squat'),
    ]) {
      tester.element(find.text('Plan')).push('/exercise/$id');
      await tester.work();
      await tester.shot(picture);
      await tester.scroll(700);
      await tester.shot('${picture}_2');
      await tester.tap(find.byTooltip('Back').hitTestable());
      await tester.work();
    }
  });
}
