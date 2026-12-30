import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import '../../providers/providers.dart';
import '../../services/training/coach.dart';
import '../exercise/swap_sheet.dart';
import '../you/reminder_sheet.dart';

/// What the coach has to say, above the workout it is about. Someone without
/// a log gets the offer to bring one along instead.
class CoachCard extends ConsumerWidget {
  const CoachCard({super.key});

  static const _import = 'import';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider).value;
    if (history == null) return const SizedBox.shrink();
    if (history.isEmpty) {
      final waved = ref.watch(
        profileProvider.select((p) => p.quiet.containsKey(_import)),
      );
      if (waved) return const SizedBox.shrink();
      return _Card(
        title: 'Used another app before?',
        text:
            'Bring your workouts from Strong, Hevy or FitNotes. Then PAL '
            'starts with your real weights.',
        action: 'Bring them',
        onAction: () => context.push('/you/import'),
        // It stays under You.
        onDismiss: () =>
            ref.read(profileProvider.notifier).hush(_import, days: 3650),
      );
    }
    final note = ref.watch(coachProvider).value;
    if (note == null) return const _ReminderOffer();
    final (action, onAction) = switch (note) {
      CoachNote(topic: CoachTopic.fewer) => (
        'Change my days',
        () => context.push<void>('/setup?from=days'),
      ),
      CoachNote(:final exercise?, :final dayId?) => (
        'Trade it',
        () => _trade(context, ref, note, exercise, dayId),
      ),
      CoachNote(:final exercise?) => (
        'See the lift',
        () => context.push<void>('/exercise/${exercise.id}'),
      ),
      _ => (null, null),
    };
    return _Card(
      coach: true,
      title: note.title,
      text: note.text,
      action: action,
      onAction: onAction,
      dismiss: note.topic == CoachTopic.stronger ? 'Got it' : 'Not now',
      onDismiss: () => _answered(ref, note),
    );
  }

  static Future<void> _answered(WidgetRef ref, CoachNote note) async {
    final profile = ref.read(profileProvider.notifier);
    await profile.hush(note.key, days: note.topic == CoachTopic.away ? 3 : 14);
    await profile.hush(coachHasSpoken, days: 1);
  }

  Future<void> _trade(
    BuildContext context,
    WidgetRef ref,
    CoachNote note,
    Exercise old,
    String dayId,
  ) async {
    final day = (await ref.read(planProvider.future))?.dayById(dayId);
    if (day == null || !context.mounted) return;
    final choice = await showSwapSheet(
      context,
      exercise: old,
      exclude: {for (final item in day.items) item.exerciseId},
    );
    if (choice == null) return;
    await swapInPlan(ref, dayId, old, choice.exercise);
    await _answered(ref, note);
    if (context.mounted) {
      showNote(
        context,
        '${choice.exercise.name} takes its place in your plan.',
      );
    }
  }
}

/// Asks once whether the phone should remind, after the first workout. Never
/// right after another remark.
class _ReminderOffer extends ConsumerWidget {
  const _ReminderOffer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (off, quiet) = ref.watch(
      profileProvider.select((p) => (p.remindAt == null, p.quiet)),
    );
    final today = ref.watch(todayProvider);
    if (!off ||
        quiet.containsKey(reminderOffer) ||
        ref.watch(coachProvider).isLoading ||
        (quiet[coachHasSpoken]?.isAfter(today) ?? false)) {
      return const SizedBox.shrink();
    }
    return _Card(
      title: 'Want a nudge on training days?',
      text: 'Your phone reminds you, and again when you miss one.',
      action: 'Remind me',
      onAction: () async {
        await turnOnReminders(ref);
        if (context.mounted) await showReminderSheet(context);
      },
      onDismiss: () =>
          ref.read(profileProvider.notifier).hush(reminderOffer, days: 3650),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.text,
    required this.onDismiss,
    this.coach = false,
    this.action,
    this.onAction,
    this.dismiss = 'Not now',
  });

  final bool coach;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final String dismiss;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 12),
    child: Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (coach)
            Text(
              'Coach',
              style: context.text.titleSmall?.copyWith(
                color: context.pal.accentText,
              ),
            ),
          Text(title, style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(text, style: context.text.bodyMedium),
          Wrap(
            children: [
              if (action != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: context.pal.accentText,
                    padding: const EdgeInsets.only(right: 16),
                  ),
                  child: Text(action!),
                ),
              TextButton(
                onPressed: onDismiss,
                style: TextButton.styleFrom(
                  foregroundColor: context.pal.soft,
                  padding: const EdgeInsets.only(right: 16),
                ),
                child: Text(dismiss),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
