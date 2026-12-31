import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/rows.dart';
import '../../providers/providers.dart';
import '../../services/reminders/reminder_plan.dart';

/// "17:00" or "5:00 PM", as the phone shows the time.
String clockTime(BuildContext context, int minutes) =>
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

/// Turns reminders on and off, and sets their time.
Future<void> showReminderSheet(BuildContext context) => showPalSheet<void>(
  context,
  title: 'Training reminders',
  builder: (_) => const _Reminders(),
);

class _Reminders extends ConsumerWidget {
  const _Reminders();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final minutes = ref.watch(profileProvider.select((p) => p.remindAt));
    final blocked =
        minutes != null && ref.watch(remindersAllowedProvider).value == false;
    final next = ref.watch(remindersProvider).value?.firstOrNull;
    final today = ref.watch(todayProvider);
    final profile = ref.read(profileProvider.notifier);
    Future<void> set(int? minutes) =>
        profile.change((p) => p.copyWith(remindAt: () => minutes));
    Future<void> turnOff() async {
      await profile.hush(reminderOffer, days: 3650);
      await set(null);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RowGroup([
          SwitchRow(
            title: 'Remind me',
            value: minutes != null,
            onChanged: (on) => on ? turnOnReminders(ref) : turnOff(),
          ),
          if (minutes != null)
            LinkRow(
              title: 'Time',
              value: clockTime(context, minutes),
              onTap: () async {
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                    hour: minutes ~/ 60,
                    minute: minutes % 60,
                  ),
                );
                if (time != null) await set(time.hour * 60 + time.minute);
              },
            ),
        ]),
        const SizedBox(height: 14),
        if (blocked)
          Remark(
            'Your phone blocks notifications from PAL, so nothing will come.',
            caution: true,
            action: TextButton(
              onPressed: () async {
                // A phone asks only once. After a no the settings are left.
                if (!await turnOnReminders(ref)) {
                  await ref.read(servicesProvider).reminders.openSettings();
                }
              },
              child: const Text('Allow notifications'),
            ),
          )
        else if (next != null)
          Text(
            'Next: ${switch (daysBetween(today, next.at)) {
              0 => 'today',
              1 => 'tomorrow',
              _ => weekdayName(next.at.weekday),
            }} at ${clockTime(context, minutes!)}',
            style: context.text.titleSmall,
          ),
        if (blocked || next != null) const SizedBox(height: 10),
        Text(
          'On your training days, and again when you miss one. Log a '
          'workout and that day stays quiet. After $maxReminders without an '
          'answer PAL stops until you open it again.',
          style: context.text.bodySmall,
        ),
        if (Theme.of(context).platform == TargetPlatform.android) ...[
          const SizedBox(height: 8),
          Text(
            'To save battery, Android can be up to an hour late. Pick a time '
            'well before you train.',
            style: context.text.bodySmall,
          ),
        ],
      ],
    );
  }
}
