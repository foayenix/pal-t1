import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../models/plan.dart';
import '../../services/training/schedule.dart';

/// This week at a glance: training days, what is done and where today is.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.plan,
    required this.today,
    required this.doneOn,
  });

  final Plan plan;
  final DateTime today;

  /// Days with a finished workout, without a time.
  final Set<DateTime> doneOn;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final monday = weekStart(today);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: _day(
                context,
                c,
                DateTime(monday.year, monday.month, monday.day + i),
              ),
            ),
        ],
      ),
    );
  }

  Widget _day(BuildContext context, PalColors c, DateTime day) {
    final isToday = day == today;
    final done = doneOn.contains(day);
    final planned = plan.trainsOn(day.weekday);
    final state = done
        ? 'done'
        : planned
            ? 'training day'
            : 'rest day';
    return Semantics(
      label: '${weekdayName(day.weekday)}, $state${isToday ? ', today' : ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            weekdayShort(day.weekday),
            style: context.text.labelSmall?.copyWith(
              color: isToday ? c.ink : c.soft,
              fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? c.good
                  : planned
                      ? (isToday ? c.accentWash : c.surface)
                      : null,
              border: done || !planned
                  ? null
                  : Border.all(
                      color: isToday ? c.accent : c.line,
                      width: isToday ? 2.5 : 1.5,
                    ),
            ),
            child: done
                ? Icon(Icons.check, size: 19, color: c.background)
                : planned
                    ? null
                    : Center(
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isToday ? c.ink : c.faint,
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
