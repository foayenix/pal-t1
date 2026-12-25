import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/reticle.dart';
import '../../models/photo.dart';
import '../../providers/providers.dart';
import '../../services/photos/photo_timeline.dart';
import 'stored_photo.dart';

/// Twelve months side by side, one photo each.
class PhotoYearView extends StatefulWidget {
  const PhotoYearView({
    super.key,
    required this.photos,
    required this.pose,
    required this.today,
  });

  /// Newest first, every pose.
  final List<ProgressPhoto> photos;
  final Pose pose;
  final DateTime today;

  @override
  State<PhotoYearView> createState() => _PhotoYearViewState();
}

class _PhotoYearViewState extends State<PhotoYearView> {
  int? _year;

  static const _names = ['first', 'second', 'third', 'fourth', 'fifth'];

  @override
  Widget build(BuildContext context) {
    final timeline = PhotoTimeline(widget.photos, widget.today);
    final last = timeline.years - 1;
    final year = (_year ?? last).clamp(0, last);
    final months = timeline.year(year, widget.pose);
    final title = timeline.isRecent(year)
        ? 'The last 12 months'
        : year < _names.length
        ? 'Your ${_names[year]} year'
        : 'Year ${year + 1}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          title,
          action: last == 0
              ? null
              : Row(
                  children: [
                    IconButton(
                      tooltip: 'Earlier',
                      onPressed: year > 0
                          ? () => setState(() => _year = year - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    IconButton(
                      tooltip: 'Later',
                      onPressed: year < last
                          ? () => setState(() => _year = year + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
        ),
        GridView.count(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 4,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: photoShape,
          children: [
            for (final (i, month) in months.indexed)
              _Month(
                month: month,
                // The year next to the first month and to each January.
                year: i == 0 || month.month.month == 1,
                now:
                    month.month.year == widget.today.year &&
                    month.month.month == widget.today.month,
              ),
          ],
        ),
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({required this.month, required this.year, required this.now});

  final PhotoMonth month;
  final bool year;
  final bool now;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final photo = month.photo;
    final date = month.month;
    final label = '${monthShort(date.month)}${year ? ' ${date.year}' : ''}';
    if (photo != null) {
      void open() => context.push('/progress/photo/${photo.id}');
      return Semantics(
        button: true,
        label: '${monthName(date.month)} ${date.year}',
        excludeSemantics: true,
        onTap: open,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              StoredPhoto(photo, small: true),
              Positioned(
                left: 4,
                bottom: 4,
                right: 4,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: FittedBox(child: PhotoLabel(label)),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: open),
              ),
            ],
          ),
        ),
      );
    }
    final empty = DecoratedBox(
      decoration: BoxDecoration(
        color: month.ahead ? null : c.control,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: now ? c.accent : (month.ahead ? c.line : c.control),
          width: now ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (now) Icon(Icons.add_a_photo_outlined, size: 22, color: c.ink),
          if (now) const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: context.text.labelSmall,
          ),
        ],
      ),
    );
    if (!now) return empty;
    return Semantics(
      button: true,
      label: 'Take photos for ${monthName(date.month)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => context.push('/progress/camera'),
        borderRadius: BorderRadius.circular(10),
        child: empty,
      ),
    );
  }
}

/// How to stand, for someone who has no photos yet.
class PosePreview extends ConsumerWidget {
  const PosePreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.pal;
    return ExcludeSemantics(
      child: Container(
        height: 250,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: CustomPaint(
          painter: _CornersPainter(c.accent),
          child: Center(
            child: BodyMap(
              height: 188,
              figure: ref.watch(profileProvider.select((p) => p.figure)),
              label: '',
              levels: const {},
            ),
          ),
        ),
      ),
    );
  }
}

class _CornersPainter extends CustomPainter {
  const _CornersPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintCorners(
    canvas,
    (Offset.zero & size).deflate(18),
    color: color,
    length: 30,
    width: 4,
    radius: 12,
  );

  @override
  bool shouldRepaint(_CornersPainter old) => old.color != color;
}
