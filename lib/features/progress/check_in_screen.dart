import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../models/check_in.dart';
import '../../models/plan.dart';
import '../../providers/providers.dart';

/// What came out of a comparison: at most two changes to say yes or no to,
/// and what PAL makes of the rest.
class CheckInScreen extends ConsumerWidget {
  const CheckInScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkIn = ref
        .watch(checkInsProvider)
        .value
        ?.where((checkIn) => checkIn.id == id)
        .firstOrNull;
    if (checkIn == null) return Scaffold(appBar: AppBar());
    final today = ref.watch(todayProvider);
    final profile = ref.watch(profileProvider);
    final changed = [
      for (final entry in checkIn.changes.entries)
        if (entry.value == Change.more) entry.key,
    ];
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          pagePadding,
          0,
          pagePadding,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${shortDate(checkIn.fromDate, now: today)} to '
                      '${shortDate(checkIn.toDate, now: today)}',
                      style: context.text.titleSmall
                          ?.copyWith(color: context.pal.soft),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      changed.isEmpty
                          ? 'No clear change yet'
                          : 'Growth in ${joinWords(changed.map((g) => g.label.toLowerCase()))}',
                      style: context.text.headlineLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${span(daysBetween(checkIn.fromDate, checkIn.toDate))}'
                      '${checkIn.usedAi ? ', with help from AI' : ''}',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              BodyMap(
                height: 128,
                figure: profile.figure,
                label: 'Areas that changed',
                levels: {
                  for (final group in changed)
                    for (final muscle in group.muscles) muscle: 1,
                },
              ),
            ],
          ),
          if (checkIn.proposals.isNotEmpty) ...[
            const SectionTitle('Change your plan?'),
            for (final (i, proposal) in checkIn.proposals.indexed)
              _Proposal(checkIn: checkIn, index: i, proposal: proposal),
          ],
          if (checkIn.notes.isNotEmpty) ...[
            SectionTitle(
              checkIn.proposals.isEmpty ? 'What it means' : 'And the rest',
            ),
            for (final note in checkIn.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(note, style: context.text.bodyMedium),
              ),
          ] else if (checkIn.proposals.isEmpty) ...[
            const SectionTitle('What it means'),
            Text(
              'Nothing to change. Keep going, and compare again in two months.',
              style: context.text.bodyMedium,
            ),
          ],
          const SizedBox(height: 14),
          const Remark(
            'Photos only decide how many sets an area gets. How much weight and '
            'how many reps comes from what you log, after every workout. A '
            'photo cannot show how strong you are.',
          ),
        ],
      ),
    );
  }
}

class _Proposal extends ConsumerWidget {
  const _Proposal({
    required this.checkIn,
    required this.index,
    required this.proposal,
  });

  final CheckIn checkIn;
  final int index;
  final PlanProposal proposal;

  /// The planned exercise this is about, if it is still as it was.
  PlanItem? _item(Plan? plan) => plan
      ?.dayById(proposal.dayId)
      ?.items
      .where((item) =>
          item.exerciseId == proposal.exerciseId &&
          item.sets == proposal.fromSets)
      .firstOrNull;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.pal;
    final exercise = ref.watch(libraryProvider).exercise(proposal.exerciseId);
    if (exercise == null) return const SizedBox.shrink();
    final open = proposal.status == ProposalStatus.open;
    final possible = _item(ref.watch(planProvider).value) != null;
    final more = proposal.toSets - proposal.fromSets;
    void answer(ProposalStatus status) {
      tapFeedback();
      ref.read(checkInsProvider.notifier).answer(checkIn, index, status);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        color:
            proposal.status == ProposalStatus.accepted ? c.goodWash : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(exercise.name, style: context.text.headlineSmall),
            Text(
              proposal.status == ProposalStatus.accepted
                  ? '${proposal.toSets} sets instead of ${proposal.fromSets}'
                  : '${proposal.fromSets} sets now, ${proposal.toSets} from '
                      'the next workout on',
              style: context.text.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(proposal.why, style: context.text.bodyMedium),
            const SizedBox(height: 14),
            if (open && possible)
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => answer(ProposalStatus.accepted),
                      child: Text('Add ${plural(more, 'set')}'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => answer(ProposalStatus.declined),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(64, 56),
                      ),
                      child: const Text('Leave it'),
                    ),
                  ),
                ],
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: switch (proposal.status) {
                  ProposalStatus.accepted => const Tag('In your plan',
                      icon: Icons.check, good: true),
                  ProposalStatus.declined => const Tag('Left as it was'),
                  ProposalStatus.open => const Tag('Your plan changed since'),
                },
              ),
          ],
        ),
      ),
    );
  }
}
