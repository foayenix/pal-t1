import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';
import '../../services/reminders/reminder_plan.dart';
import '../../services/training/check_in_rules.dart';
import '../../services/training/volume.dart';

/// The rules PAL works by, in plain words, and the research behind them.
class HowScreen extends ConsumerWidget {
  const HowScreen({super.key});

  static const _sources = [
    (
      'ACSM 2026: resistance training for muscle and strength, an overview of '
          'reviews',
      'https://doi.org/10.1249/MSS.0000000000003897',
    ),
    (
      'Pelland 2026: how many sets and sessions a week',
      'https://doi.org/10.1007/s40279-025-02344-w',
    ),
    (
      'Chaves 2024: adding weight or adding reps',
      'https://doi.org/10.1055/a-2256-5857',
    ),
    (
      'Nunes 2021: which exercise comes first',
      'https://doi.org/10.1080/17461391.2020.1733672',
    ),
    (
      'ACSM 2009: how to progress',
      'https://doi.org/10.1249/MSS.0b013e3181915670',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (low, high) = weeklyRange(
      ref.watch(profileProvider.select((p) => p.experience)),
    );
    final parts = [
      (
        'Weight and reps',
        'They come from your log and nothing else. First you add reps. When '
            'every set reaches the top of the range, PAL adds the smallest '
            'weight your gym has and you start again at the bottom of the '
            'range. If you fall short twice, or do not move for three sessions, '
            'it takes 10% off so you can build past it. After two weeks away it '
            'starts lighter too.',
      ),
      (
        'Sets',
        'Growth follows the number of hard sets a muscle gets in a week. For '
            'you PAL aims at $low to $high. An exercise counts as a full set '
            'for the muscle it is for, and as half a set for a muscle that '
            'helps: a row is one set for your back and half a set for your '
            'biceps.',
      ),
      (
        'Compound lifts',
        'Lifts that use several joints, such as squats, presses and rows, come '
            'first in a day. You get strongest in what you do first. For size '
            'the order makes no difference.',
      ),
      (
        'Days in a row',
        'If two days next to each other train the same area, PAL tells you and '
            'offers an order with more rest, when there is one. If you keep '
            'yours, it shares the sets of the week between the two days. With '
            'arms after arms, one day gets more triceps and the other more '
            'biceps.',
      ),
      (
        'The coach',
        'It works by rules too, on your phone and without AI. It speaks up '
            'when you miss two training days in a row, when a lift has not '
            'moved for six weeks, or when you do less than 60% of your plan '
            'for four weeks. First it looks at how often you trained, and only '
            'then at the exercise. When a trade is worth trying is a rule of '
            'thumb, not a result of research.',
      ),
      (
        'Reminders',
        'Your phone holds up to $maxReminders at a time, and PAL writes them '
            'again whenever you open it or finish a workout. A training day '
            'you miss moves on to the next one, so there is nothing to make '
            'up. After two missed days the reminder asks for two exercises '
            'only: a short workout is easier to start.',
      ),
      (
        'Photos',
        'Muscle grows slowly. In ten weeks of training, beginners gained about '
            '10% in the size of their thigh muscle, which is hard to see. So '
            'PAL waits ${minDaysToAdjust ~/ 7} weeks before photos can change '
            'your plan, and they can only change the number of sets. A photo '
            'cannot show how strong you are.',
      ),
      (
        'What PAL does not know',
        'It does not see your form, and it does not know how you sleep, what '
            'you eat or what hurts. If something feels wrong, trust that over '
            'any number here.',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('How PAL decides')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          pagePadding,
          0,
          pagePadding,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          for (final (i, (title, text)) in parts.indexed) ...[
            SectionTitle(title, top: i == 0 ? 4 : 26),
            Text(text, style: context.text.bodyMedium),
          ],
          const SectionTitle('Research', top: 26),
          for (final (title, link) in _sources)
            Semantics(
              link: true,
              child: InkWell(
                onTap: () => launchUrl(
                  Uri.parse(link),
                  mode: LaunchMode.externalApplication,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(title, style: context.text.bodyMedium),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        Icons.open_in_new,
                        size: 19,
                        color: context.pal.soft,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
