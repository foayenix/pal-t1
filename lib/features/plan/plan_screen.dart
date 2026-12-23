import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/sets_meter.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../../services/training/volume.dart';
import '../../services/training/week_templates.dart';
import 'day_card.dart';

/// The week: what each day trains, and whether every muscle gets enough.
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider).value;
    if (plan == null) return const Scaffold(body: SizedBox.shrink());
    final profile = ref.watch(profileProvider);
    final next = ref.watch(nextUpProvider).value;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(pagePadding, 18, pagePadding, 32),
          children: [
            Semantics(
              header: true,
              child: Text('Your week', style: context.text.headlineLarge),
            ),
            const SizedBox(height: 4),
            Text(
              '${profile.goal.label}, ${plural(plan.days.length, 'day')} a week',
              style: context.text.bodyMedium?.copyWith(color: context.pal.soft),
            ),
            const SizedBox(height: 18),
            _Overlaps(plan: plan),
            for (final day in plan.days)
              DayCard(
                day: day,
                tag: day.id == next?.day.id ? 'Next' : null,
                onTap: () => context.push('/plan/day/${day.id}'),
              ),
            const SizedBox(height: 4),
            ElevatedButton.icon(
              onPressed: () => context.push('/setup?from=days'),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Change days or split'),
            ),
            _WeeklySets(plan: plan, profile: profile),
          ],
        ),
      ),
    );
  }
}

/// Muscles that work two days in a row, with a better order when there is one.
class _Overlaps extends ConsumerWidget {
  const _Overlaps({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overlaps = findOverlaps(plan, ref.watch(libraryProvider));
    if (overlaps.isEmpty) return const SizedBox.shrink();
    final order = betterOrder(
      [for (final day in plan.days) day.weekday],
      [for (final day in plan.days) day.groups],
    );
    final better = order == null ? null : reordered(plan, order);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Remark(
        [
          for (final overlap in overlaps) overlap.text,
          if (better != null)
            'This order leaves a day in between: '
                '${better.days.map((day) => day.name).join(', ')}.',
        ].join('\n'),
        caution: true,
        action: better == null
            ? null
            : TextButton(
                onPressed: () async {
                  await ref.read(planProvider.notifier).edit((_) => better);
                  if (context.mounted) {
                    showNote(
                      context,
                      'Your week has a new order.',
                      undo: () =>
                          ref.read(planProvider.notifier).edit((_) => plan),
                    );
                  }
                },
                child: const Text('Use this order'),
              ),
      ),
    );
  }
}

class _WeeklySets extends ConsumerWidget {
  const _WeeklySets({required this.plan, required this.profile});

  final Plan plan;
  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final sets = weeklyPlanSets(plan, library);
    final range = weeklyRange(profile.experience);
    final missing = missingGroups(plan, library);
    return OneByOne(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Sets a week'),
          if (missing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Remark(
                'Your plan does not train '
                '${joinWords(missing.map((g) => g.label.toLowerCase()))}. Add an '
                'exercise to a day, or leave it that way on purpose.',
              ),
            ),
          Center(
            child: BodyMap(
              height: 210,
              figure: profile.figure,
              label: 'How much each muscle gets in a week',
              levels: {
                for (final entry in sets.entries)
                  entry.key: (entry.value / range.$1).clamp(0, 1).toDouble(),
              },
            ),
          ),
          const SizedBox(height: 14),
          SetsMeter(sets: sets, range: range),
        ],
      ),
    );
  }
}
