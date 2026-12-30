import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/pal_root.dart';
import '../../core/build.dart';
import '../../core/theme/pal_theme.dart';
import '../../core/utils/body.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/rows.dart';
import '../../models/exercise.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../setup/steps.dart';
import 'backup_actions.dart';
import 'body_sheets.dart';
import 'reminder_sheet.dart';

/// The person's answers, their data and how PAL behaves.
class YouScreen extends ConsumerWidget {
  const YouScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final bodyKg = ref.watch(bodyWeightProvider);
    final cm = profile.heightCm;
    final bmi = bodyKg == null || cm == null ? null : bodyMassIndex(bodyKg, cm);
    void change(Profile Function(Profile profile) edit) =>
        ref.read(profileProvider.notifier).change(edit);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(pagePadding, 18, pagePadding, 36),
          children: [
            Semantics(
              header: true,
              child: Text('You', style: context.text.headlineLarge),
            ),
            const SizedBox(height: 18),
            RowGroup([
              LinkRow(
                title: 'Name',
                value: profile.name.isEmpty ? 'Add' : profile.name,
                onTap: () async {
                  final name = await askName(context, profile.name);
                  if (name != null) change((p) => p.copyWith(name: name));
                },
              ),
              LinkRow(
                title: 'Height',
                value: cm == null ? 'Add' : heightText(cm, profile.unit),
                onTap: () async {
                  final height = await askHeight(
                    context,
                    cm: cm,
                    unit: profile.unit,
                  );
                  if (height != null) {
                    change(
                      (p) => p.copyWith(
                        heightCm: () => height == 0 ? null : height,
                      ),
                    );
                  }
                },
              ),
              LinkRow(
                title: 'Weight',
                detail: 'Your chart is under Progress',
                value: bodyKg == null
                    ? 'Add'
                    : bodyWeightText(bodyKg, profile.unit),
                onTap: () async {
                  final kg = await askWeight(
                    context,
                    title: 'Body weight, today',
                    kg: bodyKg,
                    unit: profile.unit,
                  );
                  if (kg != null) {
                    await ref
                        .read(weightsProvider.notifier)
                        .save(ref.read(servicesProvider).now(), kg);
                  }
                },
              ),
              if (bmi != null)
                LinkRow(
                  title: 'BMI',
                  value: number(bmi),
                  onTap: () => explainBmi(context, bmi),
                ),
            ]),
            const SectionTitle('Training'),
            RowGroup([
              LinkRow(
                title: 'Goal',
                value: profile.goal.label,
                onTap: () => _change(
                  context,
                  ref,
                  title: 'What are you training for?',
                  form: (profile, edit) =>
                      GoalStep(profile: profile, onEdit: edit),
                ),
              ),
              LinkRow(
                title: 'Experience',
                value: profile.experience.label,
                onTap: () => _change(
                  context,
                  ref,
                  title: 'How long have you been lifting?',
                  form: (profile, edit) =>
                      ExperienceChoice(profile: profile, onEdit: edit),
                ),
              ),
              LinkRow(
                title: 'Place',
                value: profile.access == GymAccess.home
                    ? '${plural(profile.equipment.length, 'thing')} at hand'
                    : profile.access.label,
                onTap: () => _change(
                  context,
                  ref,
                  title: 'Where do you train?',
                  form: (profile, edit) =>
                      PlaceStep(profile: profile, onEdit: edit),
                ),
              ),
              LinkRow(
                title: 'Workout length',
                value: '${profile.minutes} min',
                onTap: () => _change(
                  context,
                  ref,
                  title: 'Time for one workout',
                  form: (profile, edit) => Segmented(
                    values: const [30, 45, 60, 75, 90],
                    selected: profile.minutes,
                    label: (value) => '$value min',
                    onChanged: (value) =>
                        edit((p) => p.copyWith(minutes: value)),
                  ),
                ),
              ),
              LinkRow(
                title: 'Days and split',
                onTap: () => context.push('/setup?from=days'),
              ),
            ]),
            const SectionTitle('Weights'),
            Segmented(
              values: WeightUnit.values,
              selected: profile.unit,
              label: (unit) => switch (unit) {
                WeightUnit.kg => 'Kilograms',
                WeightUnit.lb => 'Pounds',
              },
              // Jumps are in the old unit, so they start over.
              onChanged: (unit) => unit == profile.unit
                  ? null
                  : change((p) => p.copyWith(unit: unit, steps: const {})),
            ),
            const SizedBox(height: 10),
            RowGroup([
              LinkRow(
                title: 'Smallest jumps in your gym',
                onTap: () => showPalSheet<void>(
                  context,
                  title: 'Smallest jumps',
                  builder: (_) => const _Jumps(),
                ),
              ),
            ]),
            const SectionTitle('App'),
            Segmented(
              values: AppearanceMode.values,
              selected: profile.appearance,
              label: (mode) => switch (mode) {
                AppearanceMode.system => 'Like the phone',
                AppearanceMode.light => 'Light',
                AppearanceMode.dark => 'Dark',
              },
              onChanged: (mode) => change((p) => p.copyWith(appearance: mode)),
            ),
            const SizedBox(height: 10),
            RowGroup([
              LinkRow(
                title: 'Body drawing',
                value: profile.figure == BodyFigure.male ? 'Male' : 'Female',
                onTap: () => showPalSheet<void>(
                  context,
                  title: 'Body in the drawings',
                  builder: (_) => Consumer(
                    builder: (context, ref, _) => FigureChoice(
                      selected: ref.watch(
                        profileProvider.select((p) => p.figure),
                      ),
                      onChanged: (figure) =>
                          change((p) => p.copyWith(figure: figure)),
                    ),
                  ),
                ),
              ),
              SwitchRow(
                title: 'Rest timer',
                detail: 'Starts after every set you tick off',
                value: profile.restTimer,
                onChanged: (on) => change((p) => p.copyWith(restTimer: on)),
              ),
              SwitchRow(
                title: 'Coach',
                detail:
                    'Speaks up on Today when a lift stands still or you '
                    'stay away',
                value: profile.coach,
                onChanged: (on) => change((p) => p.copyWith(coach: on)),
              ),
              LinkRow(
                title: 'Training reminders',
                value: switch (profile.remindAt) {
                  null => 'Off',
                  _ when ref.watch(remindersAllowedProvider).value == false =>
                    'Blocked',
                  final minutes => clockTime(context, minutes),
                },
                onTap: () => showReminderSheet(context),
              ),
              SwitchRow(
                title: 'Photo reminder',
                detail: 'On Today, four weeks after your last photos',
                value: profile.photoReminder,
                onChanged: (on) => change((p) => p.copyWith(photoReminder: on)),
              ),
            ]),
            const SectionTitle('Your data'),
            RowGroup([
              LinkRow(
                title: 'Bring workouts from another app',
                detail: 'From Strong, Hevy or FitNotes',
                onTap: () => context.push('/you/import'),
              ),
              LinkRow(
                title: 'Privacy',
                onTap: () => context.push('/you/privacy'),
              ),
              Builder(
                builder: (context) => LinkRow(
                  title: 'Save a backup',
                  detail:
                      'Everything in one file, photos included. Anyone who '
                      'has the file can open it.',
                  onTap: () => saveBackup(context, ref),
                ),
              ),
              LinkRow(
                title: 'Restore a backup',
                onTap: () => restoreBackup(context, ref, ask: true),
              ),
              LinkRow(
                title: 'Delete everything',
                danger: true,
                onTap: () => _deleteEverything(context, ref),
              ),
            ]),
            const SectionTitle('About'),
            RowGroup([
              LinkRow(
                title: 'How PAL decides',
                onTap: () => context.push('/you/how'),
              ),
              if (palContact.isNotEmpty)
                LinkRow(
                  title: 'Write to us',
                  onTap: () => launchUrl(
                    Uri(
                      scheme: 'mailto',
                      path: palContact,
                      query: 'subject=Point%20and%20Lift%20$palVersion',
                    ),
                  ),
                ),
              // RepDB's licence asks for this link, in these words.
              LinkRow(
                title: 'Exercise data by RepDB (repdb.co)',
                detail: 'The drawings that show how to do an exercise',
                onTap: () => launchUrl(
                  Uri.https('repdb.co'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              LinkRow(
                title: 'Licences',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Point and Lift',
                  applicationVersion: palVersion,
                ),
              ),
            ]),
            const SizedBox(height: 22),
            Text(
              'PAL is not medical advice. Ask your doctor first if you are '
              'pregnant, injured or have a health problem. Stop when something '
              'hurts.',
              style: context.text.bodySmall,
            ),
            const SizedBox(height: 10),
            Text('Point and Lift $palVersion', style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }

  /// Changes an answer the plan was built on, then offers a new plan.
  Future<void> _change(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required Widget Function(Profile profile, ProfileEdit edit) form,
  }) async {
    final before = ref.read(profileProvider);
    final after = await showPalSheet<Profile>(
      context,
      title: title,
      builder: (_) => _Form(profile: before, form: form),
    );
    if (after == null || !context.mounted) return;
    final changed =
        after.goal != before.goal ||
        after.experience != before.experience ||
        after.minutes != before.minutes ||
        after.access != before.access ||
        after.equipment.length != before.equipment.length ||
        !after.equipment.containsAll(before.equipment);
    if (!changed) return;
    await ref
        .read(profileProvider.notifier)
        .change(
          (p) => p.copyWith(
            goal: after.goal,
            experience: after.experience,
            minutes: after.minutes,
            access: after.access,
            equipment: after.equipment,
          ),
        );
    if (!context.mounted) return;
    if (await confirm(
          context,
          title: 'Make a new plan for this?',
          text:
              'You see it before anything changes. Your history and your '
              'weights stay.',
          yes: 'Show me',
        ) &&
        context.mounted) {
      await context.push('/setup?from=preview');
    }
  }

  Future<void> _deleteEverything(BuildContext context, WidgetRef ref) async {
    if (!await confirm(
      context,
      title: 'Delete everything?',
      text:
          'Your plan, workouts, body weight and photos on this phone. There '
          'is no copy anywhere else, unless you saved a backup.',
      yes: 'Delete everything',
      danger: true,
    )) {
      return;
    }
    final services = ref.read(servicesProvider);
    await services.backup.deleteEverything();
    await services.clearCopies();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    if (context.mounted) await PalRoot.restart(context);
  }
}

/// An answer that is only kept after a tap on "Save".
class _Form extends StatefulWidget {
  const _Form({required this.profile, required this.form});

  final Profile profile;
  final Widget Function(Profile profile, ProfileEdit edit) form;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late Profile _profile = widget.profile;

  @override
  Widget build(BuildContext context) {
    final empty =
        _profile.access == GymAccess.home && _profile.equipment.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.form(
          _profile,
          (edit) => setState(() => _profile = edit(_profile)),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: empty ? null : () => Navigator.pop(context, _profile),
          child: Text(empty ? 'Pick at least one thing' : 'Save'),
        ),
      ],
    );
  }
}

/// How much weight can be added at a time. It depends on the gym.
class _Jumps extends ConsumerWidget {
  const _Jumps();

  static const _choices = {
    WeightUnit.kg: [.5, 1.0, 1.25, 2.0, 2.5, 4.0, 5.0, 7.5, 10.0],
    WeightUnit.lb: [1.0, 2.5, 5.0, 7.5, 10.0, 15.0, 20.0],
  };

  static const _names = {
    LoadType.barbell: 'Barbell',
    LoadType.dumbbell: 'Dumbbells, each',
    LoadType.machine: 'Machines',
    LoadType.cable: 'Cables',
    LoadType.plates: 'Machines with plates',
    LoadType.kettlebell: 'Kettlebells',
    LoadType.bodyweight: 'Weight on your body',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final choices = _choices[profile.unit]!;
    void set(LoadType load, double step) => ref
        .read(profileProvider.notifier)
        .change(
          (p) => p.copyWith(
            steps: {
              ...p.steps,
              load: step,
              // These come from the same rack.
              if (load == LoadType.dumbbell) LoadType.singleDumbbell: step,
              if (load == LoadType.machine) LoadType.assisted: step,
            },
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PAL only asks for weights you can load. Set the difference between '
          'two weights next to each other.',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 10),
        for (final MapEntry(key: load, value: name) in _names.entries)
          () {
            final now = profile.stepFor(load);
            final lower = choices.where((choice) => choice < now - .01);
            final higher = choices.where((choice) => choice > now + .01);
            return StepperRow(
              label: name,
              value: '${number(now, digits: 2)} ${profile.unit.label}',
              onLess: lower.isEmpty ? null : () => set(load, lower.last),
              onMore: higher.isEmpty ? null : () => set(load, higher.first),
            );
          }(),
      ],
    );
  }
}
