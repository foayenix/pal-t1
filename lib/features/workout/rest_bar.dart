import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../providers/providers.dart';

/// The rest countdown between two sets.
class RestBar extends ConsumerStatefulWidget {
  const RestBar({super.key});

  @override
  ConsumerState<RestBar> createState() => _RestBarState();
}

class _RestBarState extends ConsumerState<RestBar> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (ref.read(restProvider) != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rest = ref.watch(restProvider);
    if (rest == null) return const SizedBox.shrink();
    final c = context.pal;
    final now = ref.read(servicesProvider).now();
    final left = rest.endsAt.difference(now).inMilliseconds / 1000;
    final seconds = left.ceil().clamp(0, 9999);
    final timer = ref.read(restProvider.notifier);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: c.ink,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (left / rest.seconds).clamp(0, 1).toDouble(),
              child: ColoredBox(color: c.background.withValues(alpha: .16)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Row(
              children: [
                Text(
                  'Rest',
                  style: context.text.labelMedium?.copyWith(
                    color: c.background,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    liveRegion: seconds <= 3,
                    child: Text(
                      clock(seconds),
                      style: context.text.headlineMedium?.copyWith(
                        color: c.background,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => timer.extend(15),
                  style: TextButton.styleFrom(foregroundColor: c.background),
                  child: const Text('+15 s'),
                ),
                TextButton(
                  onPressed: timer.stop,
                  style: TextButton.styleFrom(foregroundColor: c.background),
                  child: const Text('Skip'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
