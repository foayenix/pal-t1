import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/common.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../../services/reminders/reminder_plan.dart';
import '../../services/training/plan_builder.dart';
import '../../services/training/week_templates.dart';
import 'steps.dart';
import 'week_draft.dart';

enum SetupStep {
  you('Who is training?'),
  goal('What are you training for?'),
  about('How long have you been lifting?'),
  place('Where do you train?'),
  days('Which days?'),
  split('What does each day train?'),
  preview('Your week');

  const SetupStep(this.title);

  final String title;
}

/// The questions that make a plan. Someone who has a plan starts at a later
/// step to change it.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key, this.from = SetupStep.you});

  final SetupStep from;

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  late Profile _profile;
  late WeekDraft _week;
  late SetupStep _step = widget.from;
  Plan? _plan;

  /// Goes into the weight log at the end, if the person entered one.
  double? _bodyKg;

  /// Until the person picks days, the suggestion follows their experience.
  bool _pickedDays = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final saved = ref.read(profileProvider);
    final plan = ref.read(planProvider).value;
    if (saved.onboarded) {
      _profile = saved;
      _pickedDays = true;
      _week = plan == null
          ? WeekDraft.suggested(defaultWeekdays(3))
          : WeekDraft.of(plan);
    } else {
      final country =
          WidgetsBinding.instance.platformDispatcher.locale.countryCode;
      _profile = saved.copyWith(
        unit: const {'US', 'LR', 'MM'}.contains(country)
            ? WeightUnit.lb
            : WeightUnit.kg,
        equipment: ref.read(libraryProvider).allEquipmentIds,
      );
      _week = WeekDraft.suggested(defaultWeekdays(3));
    }
    if (_step == SetupStep.preview) _plan = _build();
  }

  Plan _build() => PlanBuilder(
    library: ref.read(libraryProvider),
    profile: _profile,
  ).build(_week.week, now: ref.read(servicesProvider).now());

  void _edit(Profile Function(Profile profile) edit) => setState(() {
    _profile = edit(_profile);
    if (!_pickedDays) {
      _week = WeekDraft.suggested(
        defaultWeekdays(_profile.experience == Experience.beginner ? 3 : 4),
      );
    }
  });

  Future<void> _remind(bool on) async {
    if (!on) return _edit((p) => p.copyWith(remindAt: () => null));
    final reminders = ref.read(servicesProvider).reminders;
    final history = await ref.read(historyProvider.future);
    final allowed = await reminders.ask();
    if (!mounted) return;
    if (!allowed) {
      showNote(
        context,
        'Your phone blocks reminders from PAL. You can change that later '
        'under You.',
      );
      return;
    }
    ref.invalidate(remindersAllowedProvider);
    _edit((p) => p.copyWith(remindAt: () => usualReminderTime(history)));
  }

  String? get _blocked => switch (_step) {
    SetupStep.place
        when _profile.access == GymAccess.home && _profile.equipment.isEmpty =>
      'Pick at least one thing',
    SetupStep.split when !_week.complete => 'Pick something for every day',
    _ => null,
  };

  void _back() {
    if (_step == widget.from) {
      context.pop();
    } else {
      setState(() => _step = SetupStep.values[_step.index - 1]);
    }
  }

  Future<void> _next() async {
    if (_step != SetupStep.preview) {
      setState(() {
        _step = SetupStep.values[_step.index + 1];
        if (_step == SetupStep.preview) _plan = _build();
      });
      return;
    }
    setState(() => _saving = true);
    final first = !_profile.onboarded;
    await ref.read(planProvider.notifier).replace(_plan!);
    await ref
        .read(profileProvider.notifier)
        .change(
          (saved) => saved.copyWith(
            name: _profile.name,
            heightCm: () => _profile.heightCm,
            goal: _profile.goal,
            experience: _profile.experience,
            unit: _profile.unit,
            figure: _profile.figure,
            access: _profile.access,
            equipment: _profile.equipment,
            minutes: _profile.minutes,
            remindAt: () => _profile.remindAt,
            onboarded: true,
          ),
        );
    if (_bodyKg case final kg?) {
      await ref
          .read(weightsProvider.notifier)
          .save(ref.read(servicesProvider).now(), kg);
    }
    if (mounted) context.go(first ? '/today' : '/plan');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final steps = SetupStep.values.sublist(widget.from.index);
    final blocked = _blocked;
    return PopScope(
      canPop: _step == widget.from,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _back),
          title: steps.length < 2
              ? null
              : Padding(
                  padding: const EdgeInsets.only(right: pagePadding),
                  child: Semantics(
                    label:
                        'Step ${steps.indexOf(_step) + 1} of '
                        '${steps.length}',
                    child: Row(
                      children: [
                        for (final step in steps)
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 6,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: step.index <= _step.index
                                    ? c.ink
                                    : c.line,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: ListView(
            key: ValueKey(_step),
            padding: const EdgeInsets.fromLTRB(pagePadding, 8, pagePadding, 28),
            children: [
              Semantics(
                header: true,
                child: Text(_step.title, style: context.text.headlineLarge),
              ),
              const SizedBox(height: 20),
              OneByOne(child: _body()),
            ],
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: c.background,
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                pagePadding,
                12,
                pagePadding,
                12,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: blocked != null || _saving ? null : _next,
                  child: Text(
                    blocked ??
                        (_step == SetupStep.preview
                            ? 'Use this plan'
                            : 'Continue'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_step) {
    SetupStep.you => YouStep(
      profile: _profile,
      onEdit: _edit,
      bodyKg: _bodyKg,
      onWeight: (kg) => setState(() => _bodyKg = kg),
    ),
    SetupStep.goal => GoalStep(profile: _profile, onEdit: _edit),
    SetupStep.about => ExperienceChoice(profile: _profile, onEdit: _edit),
    SetupStep.place => PlaceStep(profile: _profile, onEdit: _edit),
    SetupStep.days => DaysStep(
      weekdays: _week.weekdays,
      minutes: _profile.minutes,
      onDays: (days) => setState(() {
        _pickedDays = true;
        _week = _week.on(days);
      }),
      onMinutes: (minutes) => _edit((p) => p.copyWith(minutes: minutes)),
      remindAt: _profile.remindAt,
      onRemind: _remind,
    ),
    SetupStep.split => SplitStep(
      week: _week,
      onChanged: (week) => setState(() {
        _pickedDays = true;
        _week = week;
      }),
    ),
    SetupStep.preview => PreviewStep(
      plan: _plan!,
      profile: _profile,
      replaces: _profile.onboarded,
    ),
  };
}
