import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/common.dart';
import '../../models/check_in.dart';
import '../../models/muscle.dart';
import '../../models/photo.dart';
import '../../providers/providers.dart';
import '../../services/photos/photo_store.dart';
import '../../services/photos/photo_timeline.dart';
import '../../services/training/check_in_facts.dart';
import '../../services/training/check_in_rules.dart';
import '../../services/vision/recognition_api.dart';
import '../camera/photo_consent.dart';
import 'before_after.dart';
import 'progress_providers.dart';
import 'stored_photo.dart';

/// The areas someone can judge from each side.
const _seenFrom = {
  Pose.front: [
    MuscleGroup.chest,
    MuscleGroup.shoulders,
    MuscleGroup.arms,
    MuscleGroup.legs,
    MuscleGroup.core,
  ],
  Pose.side: [MuscleGroup.chest, MuscleGroup.arms, MuscleGroup.glutes],
  Pose.back: [
    MuscleGroup.back,
    MuscleGroup.shoulders,
    MuscleGroup.arms,
    MuscleGroup.glutes,
    MuscleGroup.legs,
  ],
};

/// Two sets of photos next to each other. The person says what changed, with
/// or without a first look by AI, and PAL works out what that means.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  DateTime? _from;
  DateTime? _to;
  Pose? _pose;
  final _changes = <MuscleGroup, Change>{};

  /// The area being asked about. After the last one comes the overview.
  int _question = 0;
  bool _looking = false;
  PhotoReview? _review;
  RecognitionProblem? _problem;
  bool _usedAi = false;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final days = ref.watch(photoDaysProvider);
    if (days.isEmpty) return Scaffold(appBar: AppBar());
    final to = days.where((day) => day.date == _to).firstOrNull ?? days.first;
    final from = days.where((day) => day.date == _from).firstOrNull ??
        dayToCompare(days, apart: minDaysToAdjust);
    if (from == null) return Scaffold(appBar: AppBar());
    final today = ref.watch(todayProvider);
    final poses = [
      for (final pose in Pose.values)
        if (from.poses.containsKey(pose) && to.poses.containsKey(pose)) pose,
    ];
    final groups = [
      for (final group in MuscleGroup.values)
        if (poses.any((pose) => _seenFrom[pose]!.contains(group))) group,
    ];
    final gap = daysBetween(from.date, to.date);
    final group = groups.elementAtOrNull(_question);
    final shown = poses.contains(_pose)
        ? _pose!
        : poses.where((pose) => _seenFrom[pose]!.contains(group)).firstOrNull ??
            poses.firstOrNull;
    final dates = _Dates(
      from: from.date,
      to: to.date,
      today: today,
      onFrom: () => _choose(days, before: to, after: null),
      onTo: () => _choose(days, before: null, after: from),
    );
    if (shown == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Check your plan')),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: pagePadding),
          children: [
            dates,
            const SizedBox(height: 12),
            const Remark(
              'These two days have no pose in common. Choose another date.',
              caution: true,
            ),
          ],
        ),
      );
    }
    final photos = BeforeAfter(
      before: from.poses[shown]!,
      after: to.poses[shown]!,
    );
    final choosePose = Wrap(
      spacing: 8,
      children: [
        for (final option in poses)
          ToggleChip(
            label: option.label,
            selected: option == shown,
            onTap: () => setState(() => _pose = option),
          ),
      ],
    );
    void look() => _look(poses, from, to, gap, groups);
    return PopScope(
      canPop: _question == 0 || _saving,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _goTo(_question - 1);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Check your plan')),
        body: SafeArea(
          top: false,
          child: group != null
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: pagePadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      dates,
                      if (poses.length > 1) choosePose,
                      const SizedBox(height: 10),
                      Expanded(child: Center(child: photos)),
                      _Question(
                        group: group,
                        number: _question + 1,
                        of: groups.length,
                        answer: _changes[group],
                        onAnswer: (change) {
                          tapFeedback();
                          _changes[group] = change;
                          _goTo(_question + 1);
                        },
                      ),
                      if (_question == 0 &&
                          ref.read(servicesProvider).api.available)
                        _looking
                            ? const _Looking()
                            : TextButton.icon(
                                onPressed: look,
                                icon: const Icon(Icons.auto_awesome_outlined),
                                label: const Text('Let AI fill this in first'),
                              )
                      else
                        const SizedBox(height: 16),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                            pagePadding, 0, pagePadding, 28),
                        children: [
                          dates,
                          if (poses.length > 1) choosePose,
                          const SizedBox(height: 10),
                          SizedBox(height: 360, child: Center(child: photos)),
                          if (gap < minDaysToCompare)
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Remark(
                                'These are only ${span(gap)} apart. What you '
                                'see is mostly light and posture.',
                                caution: true,
                              ),
                            ),
                          const SectionTitle('What changed'),
                          if (_note(look) case final note?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: note,
                            ),
                          for (final group in groups)
                            _Answer(
                              group: group,
                              change: _changes[group],
                              onChanged: (change) =>
                                  setState(() => _changes[group] = change),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          pagePadding, 10, pagePadding, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _changes.isEmpty || _saving
                              ? null
                              : () => _finish(from, to, gap, groups),
                          child: Text(_changes.isEmpty
                              ? 'Answer at least one'
                              : 'See what it means'),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Every question starts with the pose that shows its area best.
  void _goTo(int question) => setState(() {
        _question = question;
        _pose = null;
      });

  /// What AI made of the photos, or null when it did not look.
  Widget? _note(VoidCallback look) {
    final review = _review;
    if (review != null) {
      return Remark(
        review.comparable
            ? 'Filled in by AI from your photos. It can be wrong, and you '
                'know your body better, so change what you see differently.'
            : 'AI finds these photos hard to compare. '
                '${review.tip.isEmpty ? '' : '${review.tip} '}'
                'You can still answer by your own eye.',
        caution: !review.comparable,
      );
    }
    return switch (_problem) {
      null => null,
      final problem => Remark(
          switch (problem) {
            RecognitionProblem.offline =>
              'No connection, so AI could not look. Answer yourself, or try '
                  'again.',
            RecognitionProblem.limit =>
              'You reached today\'s limit. Answer yourself, or try again '
                  'tomorrow.',
            RecognitionProblem.failed =>
              'AI could not look at these photos. Answer yourself, or try '
                  'again.',
          },
          caution: true,
          action: problem == RecognitionProblem.limit
              ? null
              : TextButton(onPressed: look, child: const Text('Try again')),
        ),
    };
  }

  /// Sends the photos of both days. Only ever runs after a tap on the button
  /// and with permission.
  Future<void> _look(
    List<Pose> poses,
    PhotoDay from,
    PhotoDay to,
    int gap,
    List<MuscleGroup> groups,
  ) async {
    if (!await askPhotoConsent(context, ref, PhotoUse.progress) || !mounted) {
      return;
    }
    final services = ref.read(servicesProvider);
    setState(() {
      _looking = true;
      _problem = null;
    });
    PhotoReview? review;
    RecognitionProblem? problem;
    try {
      Future<PhotoPair> pair(Pose pose) async {
        final [before, after] = [
          for (final photo in [from.poses[pose]!, to.poses[pose]!])
            await photoForUpload(
                await services.photos.file(photo.file).readAsBytes()),
        ];
        return PhotoPair(pose, before, after);
      }

      review = await services.api.compare(
        [for (final pose in poses) await pair(pose)],
        days: gap,
      );
    } on RecognitionException catch (error) {
      problem = error.problem;
    } on UnreadablePhoto {
      problem = RecognitionProblem.failed;
    } on FileSystemException {
      problem = RecognitionProblem.failed;
    }
    if (!mounted) return;
    setState(() {
      _looking = false;
      _review = review;
      _problem = problem;
      _pose = null;
      _question = groups.length;
      if (review != null && review.comparable) {
        _usedAi = true;
        for (final group in groups) {
          if (review.changes[group] case final change?) {
            _changes[group] = change;
          }
        }
      }
    });
  }

  Future<void> _choose(
    List<PhotoDay> days, {
    required PhotoDay? before,
    required PhotoDay? after,
  }) async {
    final today = ref.read(todayProvider);
    final options = [
      for (final day in days)
        if ((before == null || day.date.isBefore(before.date)) &&
            (after == null || day.date.isAfter(after.date)))
          day,
    ];
    final day = await showPalSheet<PhotoDay>(
      context,
      title: before != null ? 'Compare with' : 'Newer photos',
      builder: (context) => Column(
        children: [
          for (final (i, day) in options.indexed) ...[
            if (i > 0) const Divider(),
            InkWell(
              onTap: () => Navigator.pop(context, day),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        shortDate(day.date, now: today),
                        style: context.text.titleMedium,
                      ),
                    ),
                    for (final pose in Pose.values)
                      if (day.poses[pose] case final photo?)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 44,
                              height: 66,
                              child: StoredPhoto(photo, small: true),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
    if (day == null) return;
    setState(() {
      before != null ? _from = day.date : _to = day.date;
      // The answers were about other photos.
      _changes.clear();
      _question = 0;
      _pose = null;
      _review = null;
      _problem = null;
      _usedAi = false;
    });
  }

  Future<void> _finish(
    PhotoDay from,
    PhotoDay to,
    int gap,
    List<MuscleGroup> groups,
  ) async {
    final plan = await ref.read(planProvider.future);
    if (plan == null || !mounted) return;
    setState(() => _saving = true);
    final library = ref.read(libraryProvider);
    final changes = {
      for (final group in groups)
        group: ?_changes[group],
    };
    final facts = CheckInFacts.from(
      plan: plan,
      workouts: await ref.read(historyProvider.future),
      library: library,
      from: from.date,
      to: to.date,
      bodyKg: ref.read(bodyWeightProvider),
    );
    final advice = adviseFromPhotos(
      plan: plan,
      library: library,
      profile: ref.read(profileProvider),
      days: gap,
      changes: changes,
      sessionsPlanned: facts.sessionsPlanned,
      sessionsDone: facts.sessionsDone,
      strength: facts.strength,
    );
    final id = await ref.read(checkInsProvider.notifier).add(CheckIn(
          id: 0,
          createdAt: ref.read(servicesProvider).now(),
          fromDate: from.date,
          toDate: to.date,
          changes: changes,
          notes: advice.notes,
          proposals: advice.proposals,
          usedAi: _usedAi,
        ));
    if (mounted) context.pushReplacement('/progress/check-in/$id');
  }
}

/// The two days, each a button to choose another.
class _Dates extends StatelessWidget {
  const _Dates({
    required this.from,
    required this.to,
    required this.today,
    required this.onFrom,
    required this.onTo,
  });

  final DateTime from;
  final DateTime to;
  final DateTime today;
  final VoidCallback onFrom;
  final VoidCallback onTo;

  @override
  Widget build(BuildContext context) {
    Widget button(DateTime date, VoidCallback onTap) => Semantics(
          hint: 'Choose another date',
          child: TextButton.icon(
            onPressed: onTap,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            iconAlignment: IconAlignment.end,
            icon: Icon(Icons.expand_more, size: 20, color: context.pal.soft),
            label: Text(shortDate(date, now: today)),
          ),
        );
    return Row(
      children: [
        button(from, onFrom),
        Expanded(
          child: Text(
            span(daysBetween(from, to)),
            textAlign: TextAlign.center,
            style: context.text.bodySmall,
          ),
        ),
        button(to, onTo),
      ],
    );
  }
}

/// Asks about one area, with the photos still in view.
class _Question extends StatelessWidget {
  const _Question({
    required this.group,
    required this.number,
    required this.of,
    required this.answer,
    required this.onAnswer,
  });

  final MuscleGroup group;
  final int number;
  final int of;
  final Change? answer;
  final ValueChanged<Change> onAnswer;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  'Your ${group.label.toLowerCase()}?',
                  style: context.text.headlineMedium,
                ),
              ),
            ),
            Text('$number of $of', style: context.text.bodySmall),
          ],
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, change) in Change.values.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    selected: change == answer,
                    child: ElevatedButton(
                      onPressed: () => onAnswer(change),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 64),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 10),
                        backgroundColor: change == answer ? c.ink : null,
                        foregroundColor: change == answer ? c.background : null,
                      ),
                      child: Text(change.label, textAlign: TextAlign.center),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Looking extends StatelessWidget {
  const _Looking();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 12),
            Text('Looking at your photos', style: context.text.labelLarge),
          ],
        ),
      );
}

class _Answer extends StatelessWidget {
  const _Answer({
    required this.group,
    required this.change,
    required this.onChanged,
  });

  final MuscleGroup group;
  final Change? change;
  final ValueChanged<Change> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(group.label, style: context.text.titleMedium),
            ),
            Segmented<Change?>(
              values: Change.values,
              selected: change,
              label: (change) => switch (change) {
                Change.more => 'Bigger',
                Change.same => 'Same',
                _ => 'Hard to tell',
              },
              onChanged: (change) => onChanged(change!),
            ),
          ],
        ),
      );
}
