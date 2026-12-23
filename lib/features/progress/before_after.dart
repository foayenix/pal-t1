import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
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
                        child:
                            const Icon(Icons.code, color: Color(0xFF121417)),
                      ),
                    ),
                    Positioned(left: 12, bottom: 12, child: PhotoLabel(before)),
                    Positioned(right: 12, bottom: 12, child: PhotoLabel(after)),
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
