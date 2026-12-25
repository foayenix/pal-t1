import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('exercises and their history', (tester, look) async {
    await tester.openPal(() => demo(now: now, weeks: 26, profile: look.person));
    for (final (id, picture, drawing) in [
      ('barbell_row', 'exercise', 'Two drawings'),
      ('pull_up', 'exercise_own_weight', 'Two drawings'),
      ('barbell_back_squat', 'exercise_squat', 'Two drawings'),
      ('barbell_bench_press', 'exercise_one_drawing', 'A drawing'),
      ('cable_fly', 'exercise_no_drawing', null),
    ]) {
      tester.element(find.text('Plan')).push('/exercise/$id');
      await tester.work();
      await tester.shot(picture);
      await tester.scroll(700);
      await tester.shot('${picture}_2');
      final drawings = find.bySemanticsLabel(RegExp('drawing'));
      if (drawing == null) {
        expect(drawings, findsNothing);
      } else {
        await tester.reach(find.bySemanticsLabel(RegExp('^$drawing')));
        await tester.shot('${picture}_drawing');
      }
      await tester.tap(find.byTooltip('Back').hitTestable());
      await tester.work();
    }
  });
}
