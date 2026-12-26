import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../../services/training/lifts.dart';
import 'progress_providers.dart';

/// Every exercise in the log and whether it goes up.
class LiftsView extends ConsumerWidget {
  const LiftsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lifts = ref.watch(liftsProvider).value;
    if (lifts == null) return const SizedBox.shrink();
    if (lifts.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
        children: const [
          EmptyNote(
            title: 'No lifts yet',
            text:
                'After your first workout you see here how strong you are in '
                'each exercise. After four, whether you are getting stronger.',
          ),
        ],
      );
    }
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final changes = [for (final lift in lifts) ?lift.change];
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
      itemCount: lifts.length + 1,
      separatorBuilder: (_, i) =>
          i == 0 ? const SizedBox(height: 8) : const Divider(),
      itemBuilder: (context, i) => i == 0
          ? _Summary(lifts: lifts, changes: changes)
          : _LiftRow(
              lift: lifts[i - 1],
              unit: unit,
              bodyKg: ref.watch(bodyWeightProvider),
            ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.lifts, required this.changes});

  final List<LiftProgress> lifts;
  final List<double> changes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (changes.isEmpty) {
      return Text(
        'After four sessions of an exercise you see here how much stronger you '
        'got.',
        style: context.text.bodyMedium?.copyWith(color: context.pal.soft),
      );
    }
    // The one in the middle, so a single small lift that doubled does not
    // decide it.
    final typical = ([...changes]..sort())[changes.length ~/ 2];
    final up = changes.where((change) => change >= .02).length;
    final since = lifts
        .map((lift) => lift.sessions.last.date)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          typical < .02
              ? 'About as strong'
              : '${(typical * 100).round()}% stronger',
          style: context.text.figure,
        ),
        const SizedBox(height: 4),
        Text(
          'In a typical lift, since '
          '${shortDate(since, now: ref.watch(todayProvider))}. '
          '$up of ${plural(changes.length, 'lift')} went up.',
          style: context.text.bodySmall,
        ),
      ],
    );
  }
}

class _LiftRow extends StatelessWidget {
  const _LiftRow({
    required this.lift,
    required this.unit,
    required this.bodyKg,
  });

  final LiftProgress lift;
  final WeightUnit unit;

  /// Null when the person entered no weight.
  final double? bodyKg;

  /// "1.2 times your weight", for the big lifts. Unlike BMI it says something
  /// about strength.
  String get _timesBody {
    final body = bodyKg;
    if (body == null || !lift.exercise.main) return '';
    return ', ${number(lift.values.last / body)} times your weight';
  }

  @override
  Widget build(BuildContext context) {
    final change = lift.change;
    final measure = lift.exercise.measure;
    final gained = lift.estimated || lift.values.length < 4
        ? 0
        : (lift.values.last - lift.values.first).round();
    final plain =
        lift.exercise.load != LoadType.bodyweight &&
        lift.exercise.load != LoadType.assisted;
    return InkWell(
      onTap: () => context.push('/exercise/${lift.exercise.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lift.exercise.name, style: context.text.titleMedium),
                  Text(
                    lift.estimated && plain
                        ? 'About ${unit.fromKg(lift.values.last).round()} '
                              '${unit.label} once$_timesBody'
                        : 'Last: ${setText(lift.exercise, lift.best, unit)}',
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
            if (lift.values.length > 1 && !largeText(context))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: CustomPaint(
                  size: const Size(68, 30),
                  painter: _Spark(lift.values, context.pal.accent),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 66),
              child: Text(
                change != null
                    ? (change.abs() < .02 ? 'same' : changeText(change))
                    : gained == 0
                    ? ''
                    : '${gained > 0 ? '+' : ''}$gained '
                          '${measure == Measure.reps
                              ? 'reps'
                              : measure == Measure.seconds
                              ? 's'
                              : 'min'}',
                textAlign: TextAlign.right,
                style: context.text.column.copyWith(
                  color: (change ?? 0) >= .02 || gained > 0
                      ? context.pal.good
                      : context.pal.soft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shape of a trend, without numbers. The exercise's page has those.
class _Spark extends CustomPainter {
  const _Spark(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final low = values.reduce(min);
    // At least 10% from bottom to top, so small steps do not look like leaps.
    final high = max(values.reduce(max), low * 1.1);
    Offset at(int i) => Offset(
      3 + (size.width - 6) * i / (values.length - 1),
      size.height -
          3 -
          (size.height - 6) *
              (high == low ? 0 : (values[i] - low) / (high - low)),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(at(values.length - 1), 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Spark old) => old.values != values || old.color != color;
}
