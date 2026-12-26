import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/rows.dart';
import '../../models/exercise.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../../services/import/exercise_names.dart';
import '../../services/import/past_workouts.dart';
import '../../services/import/workout_file.dart';
import '../exercise/exercise_picker.dart';

/// Brings workouts from another app into the log. Nothing is added before the
/// person has seen what PAL makes of the file.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  OldLog? _log;
  Map<String, Exercise?> _match = const {};
  WeightUnit _unit = WeightUnit.kg;
  bool _bothDumbbells = false;
  List<PastWorkout> _workouts = const [];

  /// How many of [_workouts] the log has already.
  int _known = 0;

  /// How many workouts came from another app before.
  int _earlier = 0;
  String? _problem;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _countEarlier();
  }

  Future<void> _countEarlier() async {
    final count = await ref.read(servicesProvider).workouts.countPast();
    if (mounted) setState(() => _earlier = count);
  }

  Future<void> _choose() async {
    final services = ref.read(servicesProvider);
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      // Phones disagree about what kind of file a CSV is, and grey it out when
      // asked for one. So any file can be picked, and PAL looks inside.
      final picked = await FilePicker.pickFile();
      if (picked != null) {
        final log = await compute(
          readWorkoutFile,
          await File(picked.path!).readAsBytes(),
        );
        final names = ExerciseNames(ref.read(libraryProvider));
        if (!mounted) return;
        _log = log;
        _match = {
          for (final name in log.exercises.keys) name: names.find(name),
        };
        _unit = ref.read(profileProvider).unit;
        await _convert();
      }
    } on UnreadableLog catch (error) {
      problem = error.message;
    } on Exception {
      problem = 'The file could not be opened.';
    } finally {
      await services.clearCopies();
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _problem = problem;
      });
    }
  }

  Future<void> _convert() async {
    final workouts = pastWorkouts(
      _log!,
      match: _match,
      unit: _unit,
      bothDumbbells: _bothDumbbells,
    );
    final known = await ref
        .read(servicesProvider)
        .workouts
        .countKnown(workouts);
    if (!mounted) return;
    setState(() {
      _workouts = workouts;
      _known = known;
    });
  }

  Future<void> _pick(String name) async {
    final exercise = await pickExercise(context);
    if (exercise == null) return;
    _match = {..._match, name: exercise};
    await _convert();
  }

  /// For a name that PAL found by itself, or that the person chose before.
  Future<void> _change(String name) async {
    final other = await showPalSheet<bool>(
      context,
      title: name,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'PAL adds this as ${_match[name]!.name}.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Choose another exercise'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Leave it out'),
          ),
        ],
      ),
    );
    if (other == null || !mounted) return;
    if (other) return _pick(name);
    _match = {..._match, name: null};
    await _convert();
  }

  Future<void> _add() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final version = ref.read(logVersionProvider.notifier);
    final int added;
    try {
      added = await ref
          .read(servicesProvider)
          .workouts
          .addPast(_workouts, _log!.app);
    } on Exception {
      if (mounted) setState(() => _busy = false);
      showNoteOn(
        messenger,
        'The workouts could not be saved. Nothing was added. Is there enough '
        'storage?',
      );
      return;
    }
    version.bump();
    if (mounted) context.pop();
    showNoteOn(
      messenger,
      '${plural(added, 'workout')} added. You find them under Progress.',
    );
  }

  Future<void> _remove() async {
    if (!await confirm(
      context,
      title: 'Remove ${plural(_earlier, 'workout')}?',
      text:
          'Everything that came from another app. The workouts you did with '
          'PAL stay.',
      yes: 'Remove',
      danger: true,
    )) {
      return;
    }
    await ref.read(servicesProvider).workouts.removePast();
    ref.read(logVersionProvider.notifier).bump();
    if (!mounted) return;
    setState(() => _earlier = 0);
    showNote(context, 'Removed.');
  }

  @override
  Widget build(BuildContext context) {
    final log = _log;
    final left = _workouts.length - _known;
    return Scaffold(
      appBar: AppBar(title: const Text('Bring your workouts')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(pagePadding, 4, pagePadding, 28),
        children: log == null ? _start(context) : _found(context, log),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: context.pal.background,
          border: Border(top: BorderSide(color: context.pal.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: pagePadding,
              vertical: 12,
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy || (log != null && left == 0)
                    ? null
                    : log == null
                    ? _choose
                    : _add,
                child: Text(
                  _busy
                      ? 'One moment…'
                      : log == null
                      ? 'Choose the file'
                      : left == 0
                      ? 'Nothing new to add'
                      : 'Add ${plural(left, 'workout')}',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _start(BuildContext context) {
    Widget step(String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.titleMedium),
          const SizedBox(height: 2),
          Text(text, style: context.text.bodyMedium),
        ],
      ),
    );
    return [
      if (_problem case final problem?) ...[
        Remark(problem, caution: true, icon: Icons.error_outline),
        const SizedBox(height: 18),
      ],
      Text(
        'Your old app can write all your workouts into one file. PAL reads it '
        'on this phone and carries on from your real weights.',
        style: context.text.bodyLarge,
      ),
      const SectionTitle('1. Export', top: 24),
      step('Strong', 'Open its settings and look for the export of your data.'),
      step('Hevy', 'Profile, Settings, Export & Import Data.'),
      step(
        'FitNotes',
        'Open its settings and look for the spreadsheet export.',
      ),
      const SectionTitle('2. Save the file on this phone', top: 14),
      Text(
        defaultTargetPlatform == TargetPlatform.iOS
            ? 'Pick "Save to Files" when it asks where to send it.'
            : 'Your Downloads folder is fine.',
        style: context.text.bodyMedium,
      ),
      const SectionTitle('3. Choose it here', top: 24),
      Text(
        'You see what PAL found before anything is added.',
        style: context.text.bodyMedium,
      ),
      if (_earlier > 0) ...[
        const SizedBox(height: 24),
        RowGroup([
          LinkRow(
            title: 'Remove what I brought before',
            detail: plural(_earlier, 'workout'),
            danger: true,
            onTap: _remove,
          ),
        ]),
      ],
    ];
  }

  List<Widget> _found(BuildContext context, OldLog log) {
    final counts = log.exercises;
    final open = [
      for (final name in counts.keys)
        if (_match[name] == null) name,
    ];
    final matched = [
      for (final name in counts.keys)
        if (_match[name] != null) name,
    ];
    final sets = _workouts.fold(0, (total, workout) => total + workout.sets);
    final dumbbells = _match.values.any(
      (exercise) => exercise?.load == LoadType.dumbbell,
    );
    final first = log.workouts.first.startedAt;
    final last = log.workouts.last.startedAt;
    return [
      Text(plural(log.workouts.length, 'workout'), style: context.text.figure),
      const SizedBox(height: 4),
      Text(
        '${log.app == GymApp.other ? '' : 'From ${log.app.label}, '}'
        '${shortDate(first)} to ${shortDate(last)}. PAL can use '
        '${thousands(sets)} sets.',
        style: context.text.bodySmall,
      ),
      if (_known > 0)
        Text(
          '${plural(_known, 'workout is', 'workouts are')} in PAL already and '
          '${_known == 1 ? 'stays as it is' : 'stay as they are'}.',
          style: context.text.bodySmall,
        ),
      if (log.unreadable > 0)
        Text(
          '${plural(log.unreadable, 'row')} had no date that PAL can read.',
          style: context.text.bodySmall,
        ),
      if (log.needsUnit) ...[
        const SectionTitle('The weights are in', top: 24),
        Segmented(
          values: WeightUnit.values,
          selected: _unit,
          label: (unit) => switch (unit) {
            WeightUnit.kg => 'Kilograms',
            WeightUnit.lb => 'Pounds',
          },
          onChanged: (unit) {
            _unit = unit;
            _convert();
          },
        ),
        const SizedBox(height: 8),
        Text(
          'The file does not say. A wrong answer makes every weight wrong.',
          style: context.text.bodySmall,
        ),
      ],
      if (dumbbells) ...[
        const SectionTitle('For dumbbells I wrote down', top: 24),
        Segmented(
          values: const [false, true],
          selected: _bothDumbbells,
          label: (both) => both ? 'Both together' : 'One of them',
          onChanged: (both) {
            _bothDumbbells = both;
            _convert();
          },
        ),
      ],
      if (open.isNotEmpty) ...[
        const SectionTitle('PAL does not know these', top: 26),
        Text(
          'They stay out, unless you say which exercise they are. Only pick '
          'one that is really the same: PAL goes on from these weights.',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 10),
        RowGroup([
          for (final name in open)
            LinkRow(
              title: name,
              detail: plural(counts[name]!, 'set'),
              value: 'Choose',
              onTap: () => _pick(name),
            ),
        ]),
      ],
      if (matched.isNotEmpty) ...[
        const SectionTitle('PAL knows these', top: 26),
        RowGroup([
          for (final name in matched)
            LinkRow(
              title: _match[name]!.name,
              detail: '"$name", ${plural(counts[name]!, 'set')}',
              onTap: () => _change(name),
            ),
        ]),
      ],
    ];
  }
}
