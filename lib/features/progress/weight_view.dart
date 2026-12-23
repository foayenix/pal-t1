import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/number_sheet.dart';
import '../../core/widgets/trend_chart.dart';
import '../../models/photo.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';

/// Body weight over time. PAL shows it and draws no conclusions from it.
class WeightView extends ConsumerWidget {
  const WeightView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weights = ref.watch(weightsProvider).value;
    if (weights == null) return const SizedBox.shrink();
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final today = ref.watch(todayProvider);
    final last = weights.lastOrNull;
    final button = ElevatedButton.icon(
      onPressed: () => _enter(context, ref, last?.kg ?? 75, unit,
          ref.read(servicesProvider).now()),
      icon: const Icon(Icons.add),
      label: const Text('Add today\'s weight'),
    );
    if (last == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
        children: [
          EmptyNote(
            title: 'Body weight, if you want',
            text: 'It helps to explain your photos. Once a week is enough, in '
                'the morning before breakfast. A single day says little.',
            action: button,
          ),
        ],
      );
    }
    final first = weights.first;
    final change = unit.fromKg(last.kg - first.kg);
    return ListView(
      padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
      children: [
        Text(
          '${number(unit.fromKg(last.kg))} ${unit.label}',
          style: context.text.figure,
        ),
        const SizedBox(height: 4),
        Text(
          weights.length == 1
              ? relativeDay(last.date, today)
              : change.abs() < .3
                  ? 'About the same as on ${shortDate(first.date, now: today)}'
                  : '${number(change.abs())} ${unit.label} '
                      '${change > 0 ? 'more' : 'less'} than on '
                      '${shortDate(first.date, now: today)}',
          style: context.text.bodySmall,
        ),
        if (weights.length > 1) ...[
          const SizedBox(height: 14),
          TrendChart(
            points: [
              for (final entry in weights)
                (date: entry.date, value: unit.fromKg(entry.kg)),
            ],
            now: today,
            format: (value) => '${number(value)} ${unit.label}',
          ),
        ],
        const SizedBox(height: 18),
        button,
        const SizedBox(height: 14),
        for (final (i, entry) in weights.reversed.take(30).indexed) ...[
          if (i > 0) const Divider(),
          _WeightRow(
            entry: entry,
            unit: unit,
            today: today,
            onTap: () => _enter(context, ref, entry.kg, unit, entry.date),
            onDelete: () async {
              final notifier = ref.read(weightsProvider.notifier);
              await notifier.delete(entry);
              if (context.mounted) {
                showNote(
                  context,
                  'Weight deleted.',
                  undo: () => notifier.save(entry.date, entry.kg),
                );
              }
            },
          ),
        ],
      ],
    );
  }

  Future<void> _enter(
    BuildContext context,
    WidgetRef ref,
    double kg,
    WeightUnit unit,
    DateTime date,
  ) async {
    final today = ref.read(todayProvider);
    final value = await showNumberSheet(
      context,
      title: 'Body weight, ${relativeDay(date, today).toLowerCase()}',
      value: double.parse(unit.fromKg(kg).toStringAsFixed(1)),
      step: unit == WeightUnit.kg ? .1 : .2,
      unit: unit.label,
      min: unit == WeightUnit.kg ? 25 : 55,
      max: unit == WeightUnit.kg ? 350 : 770,
    );
    if (value == null) return;
    await ref.read(weightsProvider.notifier).save(date, unit.toKg(value));
  }
}

class _WeightRow extends StatelessWidget {
  const _WeightRow({
    required this.entry,
    required this.unit,
    required this.today,
    required this.onTap,
    required this.onDelete,
  });

  final BodyWeight entry;
  final WeightUnit unit;
  final DateTime today;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(
                relativeDay(entry.date, today),
                style: context.text.bodyMedium,
              ),
            ),
            Text(
              '${number(unit.fromKg(entry.kg))} ${unit.label}',
              style: context.text.column,
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Delete the weight of '
                  '${shortDate(entry.date, now: today)}',
              onPressed: onDelete,
              icon: Icon(Icons.close, size: 20, color: context.pal.faint),
            ),
          ],
        ),
      );
}
