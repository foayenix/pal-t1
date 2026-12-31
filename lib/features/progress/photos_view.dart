import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/check_in.dart';
import '../../models/photo.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../../services/photos/photo_timeline.dart';
import '../../services/training/check_in_rules.dart';
import 'before_after.dart';
import 'import_photos.dart';
import 'photo_year.dart';
import 'progress_providers.dart';
import 'stored_photo.dart';
import 'time_lapse.dart';

/// Growth in pictures: then and now, what happened in between, and the year
/// month by month.
class PhotosView extends ConsumerStatefulWidget {
  const PhotosView({super.key});

  @override
  ConsumerState<PhotosView> createState() => _PhotosViewState();
}

class _PhotosViewState extends ConsumerState<PhotosView> {
  Pose? _pose;
  int? _before;
  int? _after;
  bool _playing = false;

  void _show(Pose pose) => setState(() {
    _pose = pose;
    _before = _after = null;
    _playing = false;
  });

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(photosProvider).value;
    if (photos == null) return const SizedBox.shrink();
    if (photos.isEmpty) return const _NoPhotos();

    final poses = [
      for (final pose in Pose.values)
        if (photos.any((photo) => photo.pose == pose)) pose,
    ];
    final pose = poses.contains(_pose) ? _pose! : poses.first;
    final mine = photos.where((photo) => photo.pose == pose).toList();
    ProgressPhoto? byId(int? id) =>
        mine.where((photo) => photo.id == id).firstOrNull;
    final after = byId(_after) ?? mine.first;
    final before = byId(_before) ?? mine.last;
    final today = ref.watch(todayProvider);
    final due = daysBetween(photos.first.takenAt, today) >= minDaysToCompare;

    void takePhotos() => context.push('/progress/camera');
    return ListView(
      padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
      children: [
        const _LostPhotos(),
        if (poses.length > 1) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final option in poses)
                ToggleChip(
                  label: option.label,
                  selected: option == pose,
                  onTap: () => _show(option),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (mine.length == 1) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: photoShape,
              child: StoredPhoto(mine.single),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Your starting point, ${shortDate(mine.single.takenAt, now: today)}',
            style: context.text.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Take the next ones in about four weeks, in the same spot and the '
            'same light. Then you can slide between then and now here.',
            style: context.text.bodyMedium?.copyWith(color: context.pal.soft),
          ),
        ] else ...[
          if (_playing)
            TimeLapse(
              photos: mine.reversed.toList(),
              onDone: () => setState(() => _playing = false),
            )
          else
            Stack(
              children: [
                BeforeAfter(before: before, after: after),
                Positioned(
                  right: 10,
                  top: 10,
                  child: IconButton(
                    tooltip: 'Play all ${mine.length} photos',
                    onPressed: () => setState(() => _playing = true),
                    icon: const Icon(Icons.play_arrow),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: .6),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          PhotoDates(
            before: before.takenAt,
            after: after.takenAt,
            today: today,
            onBefore: () async {
              final photo = await _choose(mine, 'Compare with');
              if (photo != null) setState(() => _before = photo.id);
            },
            onAfter: () async {
              final photo = await _choose(mine, 'Show');
              if (photo != null) setState(() => _after = photo.id);
            },
          ),
          const SizedBox(height: 6),
        ],
        const SizedBox(height: 12),
        if (due)
          FilledButton.icon(
            onPressed: takePhotos,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Take new photos'),
          )
        else
          ElevatedButton.icon(
            onPressed: takePhotos,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Take photos'),
          ),
        if (before.id != after.id)
          _Meanwhile(from: before.takenAt, to: after.takenAt),
        const _CheckIns(),
        PhotoYearView(photos: photos, pose: pose, today: today),
        const SizedBox(height: 8),
        const ImportButton(first: false),
      ],
    );
  }

  Future<ProgressPhoto?> _choose(List<ProgressPhoto> photos, String title) =>
      showPalSheet<ProgressPhoto>(
        context,
        title: title,
        builder: (context) => GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: photoShape,
          children: [
            for (final photo in photos)
              _Thumbnail(
                photo: photo,
                label: shortDate(photo.takenAt, now: ref.read(todayProvider)),
                onTap: () => Navigator.pop(context, photo),
              ),
          ],
        ),
      );
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.photo,
    required this.label,
    required this.onTap,
  });

  final ProgressPhoto photo;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          StoredPhoto(photo, small: true),
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: PhotoLabel(label),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(onTap: onTap),
          ),
        ],
      ),
    ),
  );
}

/// What the log says about the time between two photos.
class _Meanwhile extends ConsumerWidget {
  const _Meanwhile({required this.from, required this.to});

  final DateTime from;
  final DateTime to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (first, last) = from.isBefore(to) ? (from, to) : (to, from);
    final facts = ref
        .watch(meanwhileProvider((from: dayOf(first), to: dayOf(last))))
        .value;
    if (facts == null || facts.isEmpty) return const SizedBox.shrink();
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final change = facts.weightChange;
    return OneByOne(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('In between'),
          Panel(
            child: OneByOne(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (facts.workouts > 0)
                    _row(context, 'Workouts', '${facts.workouts}'),
                  if (change != null)
                    _row(context, 'Body weight', _weightChange(change, unit)),
                  if (facts.strength.isNotEmpty) ...[
                    const Divider(height: 25),
                    Text('How much stronger', style: context.text.bodySmall),
                    const SizedBox(height: 4),
                    for (final (group, gain) in facts.strength)
                      _row(
                        context,
                        group.label,
                        changeText(gain),
                        good: gain >= .02,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _weightChange(double kg, WeightUnit unit) {
    final value = unit.fromKg(kg);
    if (value.abs() < .3) return 'about the same';
    return '${value > 0 ? '+' : ''}${number(value)} ${unit.label}';
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool good = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: MergeSemantics(
      child: Row(
        children: [
          Expanded(child: Text(label, style: context.text.bodyMedium)),
          Text(
            value,
            style: context.text.titleMedium?.copyWith(
              color: good ? context.pal.good : null,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Offers the next check-in and leads back to earlier ones.
class _CheckIns extends ConsumerWidget {
  const _CheckIns();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(photoDaysProvider);
    final checkIns = ref.watch(checkInsProvider).value ?? const <CheckIn>[];
    final today = ref.watch(todayProvider);
    final base = dayToCompare(days, apart: minDaysToAdjust);
    if (base == null && checkIns.isEmpty) return const SizedBox.shrink();
    final gap = base == null ? 0 : daysBetween(base.date, days.first.date);
    final done = checkIns.any(
      (checkIn) => daysBetween(checkIn.toDate, days.first.date) == 0,
    );
    final short = shortDate;
    return OneByOne(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Check your plan'),
          if (base != null && gap < minDaysToCompare)
            Text(
              'Your photos are ${span(gap)} apart. From four weeks on you can '
              'check your plan with them. Before that you mostly see light and '
              'posture.',
              style: context.text.bodyMedium?.copyWith(color: context.pal.soft),
            )
          else if (base != null && !done)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Say what changed since ${short(base.date, now: today)}. PAL '
                    'puts that next to your training log and tells you if your '
                    'plan needs more work somewhere.',
                    style: context.text.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () => context.push('/progress/compare'),
                    child: Text('Compare ${span(gap)}'),
                  ),
                ],
              ),
            ),
          for (final (i, checkIn) in checkIns.indexed) ...[
            if (i > 0) const Divider(),
            InkWell(
              onTap: () => context.push('/progress/check-in/${checkIn.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${short(checkIn.fromDate, now: today)} to '
                            '${short(checkIn.toDate, now: today)}',
                            style: context.text.titleMedium,
                          ),
                          Text(_result(checkIn), style: context.text.bodySmall),
                        ],
                      ),
                    ),
                    if (checkIn.proposals.any(
                      (p) => p.status == ProposalStatus.open,
                    ))
                      const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Tag('Waits for you'),
                      ),
                    Icon(Icons.chevron_right, color: context.pal.faint),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _result(CheckIn checkIn) {
    final more = [
      for (final entry in checkIn.changes.entries)
        if (entry.value == Change.more) entry.key.label.toLowerCase(),
    ];
    return more.isEmpty
        ? 'No clear change'
        : 'Bigger or clearer: ${joinWords(more)}';
  }
}

class _LostPhotos extends ConsumerWidget {
  const _LostPhotos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lost = ref.watch(lostPhotosProvider).value ?? 0;
    if (lost == 0) return const SizedBox.shrink();
    final photos = plural(lost, 'photo');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Remark(
        [
          '$photos did not come along to this phone.',
          if (Theme.of(context).platform == TargetPlatform.android)
            'Android leaves photos out of its own backup.',
          'If you saved a backup in PAL, restore it under You.',
        ].join(' '),
        caution: true,
        action: TextButton(
          onPressed: () async {
            final sure = await confirm(
              context,
              title: 'Forget $photos?',
              text:
                  'PAL stops looking for them. A backup you saved still has '
                  'them.',
              yes: 'Forget',
              danger: true,
            );
            if (sure) await ref.read(photosProvider.notifier).forgetLost();
          },
          child: const Text('Forget them'),
        ),
      ),
    );
  }
}

class _NoPhotos extends ConsumerWidget {
  const _NoPhotos();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
    children: [
      const _LostPhotos(),
      const PosePreview(),
      const SizedBox(height: 22),
      Text('Take your first photos', style: context.text.headlineMedium),
      const SizedBox(height: 6),
      Text(
        'You look at yourself every day, so you do not see yourself change. '
        'Photos from the same spot, once a month, show it. You cannot take '
        'a "before" photo later.',
        style: context.text.bodyMedium,
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: () => context.push('/progress/camera'),
        icon: const Icon(Icons.photo_camera_outlined),
        label: const Text('Take photos'),
      ),
      const SizedBox(height: 10),
      const ImportButton(first: true),
      const SizedBox(height: 18),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, size: 20, color: context.pal.soft),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'They stay in PAL on this phone, not in your photo library. '
              'Nobody else sees them unless you ask for an AI check, and '
              'PAL asks you before that.',
              style: context.text.bodySmall,
            ),
          ),
        ],
      ),
    ],
  );
}
