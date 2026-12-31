import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/reticle.dart';
import '../../providers/providers.dart';
import '../you/backup_actions.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.pal;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 36),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PalMark(size: 116, corners: c.ink, plate: c.accent),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 40),
                      Semantics(
                        header: true,
                        child: Text(
                          'Point and Lift',
                          style: context.text.displaySmall,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        // No promise that a build without a server can't keep.
                        ref.watch(servicesProvider).api.available
                            ? 'A plan for your week that tells you when to add '
                                  'weight. Point at a machine to learn how to '
                                  'use it, and at yourself to see what changed.'
                            : 'A plan for your week that tells you when to add '
                                  'weight. Look up a machine to learn how to '
                                  'use it, and take photos to see what changed.',
                        style: context.text.bodyLarge,
                      ),
                      const SizedBox(height: 28),
                      FilledButton(
                        onPressed: () => context.push('/setup'),
                        child: const Text('I\'m 18 or older, start'),
                      ),
                      TextButton(
                        onPressed: () =>
                            restoreBackup(context, ref, ask: false),
                        child: const Text('Restore a backup'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Ask your doctor first if you are pregnant, injured or '
                        'have a health problem. Stop when something hurts.',
                        textAlign: TextAlign.center,
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
