import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/photo.dart';
import '../../providers/providers.dart';
import 'stored_photo.dart';

/// Two photos on top of each other, with a line to drag between them. What is
/// left of the line is the older one.
class BeforeAfter extends ConsumerStatefulWidget {
  const BeforeAfter({super.key, required this.before, required this.after});

  final ProgressPhoto before;
  final ProgressPhoto after;

  @override
  ConsumerState<BeforeAfter> createState() => _BeforeAfterState();
}

class _BeforeAfterState extends ConsumerState<BeforeAfter> {
  double _line = .5;

  void _moveTo(double part) =>
      setState(() => _line = part.clamp(0, 1).toDouble());

  Widget _date(String text, Alignment corner) => Expanded(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: corner,
      child: PhotoLabel(text),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final before = shortDate(widget.before.takenAt, now: today);
    final after = shortDate(widget.after.takenAt, now: today);
    return Semantics(
      slider: true,
      label: '${widget.before.pose.label}, $before next to $after',
      value: '${(_line * 100).round()}% $before',
      increasedValue: '${((_line + .1).clamp(0, 1) * 100).round()}% $before',
      decreasedValue: '${((_line - .1).clamp(0, 1) * 100).round()}% $before',
      onIncrease: () => _moveTo(_line + .1),
      onDecrease: () => _moveTo(_line - .1),
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: AspectRatio(
          aspectRatio: photoShape,
          child: LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth;
              final x = width * _line;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (event) => _moveTo(event.localPosition.dx / width),
                onHorizontalDragUpdate: (event) =>
                    _moveTo(event.localPosition.dx / width),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    StoredPhoto(widget.after),
                    ClipRect(
                      clipper: _LeftOf(x),
                      child: StoredPhoto(widget.before),
                    ),
                    Positioned(
                      left: x - 1.5,
                      top: 0,
                      bottom: 0,
                      child: Container(width: 3, color: Colors.white),
                    ),
                    Positioned(
                      left: x - 22,
                      bottom: box.maxHeight * .22,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.code, color: Color(0xFF121417)),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Row(
                        spacing: 8,
                        children: [
                          _date(before, Alignment.bottomLeft),
                          _date(after, Alignment.bottomRight),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LeftOf extends CustomClipper<Rect> {
  const _LeftOf(this.x);

  final double x;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, 0, x, size.height);

  @override
  bool shouldReclip(_LeftOf old) => old.x != x;
}

/// The dates of the two photos, each a button to choose another.
class PhotoDates extends StatelessWidget {
  const PhotoDates({
    super.key,
    required this.before,
    required this.after,
    required this.today,
    required this.onBefore,
    required this.onAfter,
  });

  final DateTime before;
  final DateTime after;
  final DateTime today;
  final VoidCallback onBefore;
  final VoidCallback onAfter;

  @override
  Widget build(BuildContext context) {
    Widget button(DateTime date, String hint, VoidCallback onTap) => Semantics(
      hint: hint,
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
    final first = button(before, 'Choose the older photo', onBefore);
    final last = button(after, 'Choose the newer photo', onAfter);
    final between = Text(
      span(daysBetween(before, after).abs()),
      textAlign: TextAlign.center,
      style: context.text.bodySmall,
    );
    if (largeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: first),
              ),
              Expanded(
                child: Align(alignment: Alignment.centerRight, child: last),
              ),
            ],
          ),
          between,
        ],
      );
    }
    return Row(
      children: [
        first,
        Expanded(child: between),
        last,
      ],
    );
  }
}
