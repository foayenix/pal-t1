import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';

/// What a photo is sent for. Each needs its own permission.
enum PhotoUse { equipment, progress }

/// Whether the person agreed to the current privacy text for a use.
final photoConsentProvider = Provider.family<bool, PhotoUse>((ref, use) {
  final profile = ref.watch(profileProvider);
  return ref.watch(servicesProvider).privacy.covers(switch (use) {
    PhotoUse.equipment => profile.scanConsentAt,
    PhotoUse.progress => profile.photoConsentAt,
  });
});

Future<void> setPhotoConsent(WidgetRef ref, PhotoUse use, {required bool on}) {
  final services = ref.read(servicesProvider);
  final now = services.now();
  final text = services.privacy.updated;
  // On a phone with a clock that runs behind, "now" can be before the text
  // that was just agreed to.
  final at = !on ? null : (now.isBefore(text) ? text : now);
  return ref
      .read(profileProvider.notifier)
      .change(
        (profile) => switch (use) {
          PhotoUse.equipment => profile.copyWith(scanConsentAt: () => at),
          PhotoUse.progress => profile.copyWith(photoConsentAt: () => at),
        },
      );
}

/// Says exactly where a photo goes and asks for permission.
class PhotoConsent extends ConsumerWidget {
  const PhotoConsent({
    super.key,
    required this.use,
    required this.onAgree,
    required this.onRefuse,
    required this.agreeLabel,
    required this.refuseLabel,
  });

  final PhotoUse use;
  final VoidCallback onAgree;
  final VoidCallback onRefuse;
  final String agreeLabel;
  final String refuseLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scan = use == PhotoUse.equipment;
    final points = [
      (
        Icons.north_east,
        scan
            ? 'The photo goes to PAL\'s server and on to Anthropic. Its AI, '
                  'Claude, says which equipment it sees.'
            : 'The photos of this check-in go to PAL\'s server and on to '
                  'Anthropic. Its AI, Claude, says in which areas it sees growth.',
      ),
      (
        Icons.timer_outlined,
        'PAL\'s server does not keep it. Anthropic says it deletes it within 30 '
            'days, with few exceptions, and does not train AI on it.',
      ),
      (
        Icons.help_outline,
        scan
            ? 'AI makes mistakes. Check that the name fits before you load '
                  'weight.'
            : 'AI makes mistakes. You check and change its answer, and your '
                  'plan only changes when you say so.',
      ),
      if (scan)
        (Icons.people_outline, 'Try to keep other people out of the photo.')
      else
        (
          Icons.touch_app_outlined,
          'It only happens when you tap the button. You can also compare the '
              'photos yourself.',
        ),
    ];
    return OneByOne(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (icon, text) in points)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: context.pal.accentText, size: 24),
                  const SizedBox(width: 14),
                  Expanded(child: Text(text, style: context.text.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: () async {
              await setPhotoConsent(ref, use, on: true);
              onAgree();
            },
            child: Text(agreeLabel),
          ),
          const SizedBox(height: 10),
          ElevatedButton(onPressed: onRefuse, child: Text(refuseLabel)),
          Center(
            child: TextButton(
              onPressed: () => context.push('/you/privacy'),
              child: const Text('Read the privacy policy'),
            ),
          ),
          Text(
            'You can take this back under You, Privacy.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Asks for permission in a sheet when it is not there yet.
Future<bool> askPhotoConsent(
  BuildContext context,
  WidgetRef ref,
  PhotoUse use, {
  required String agreeLabel,
}) async {
  if (ref.read(photoConsentProvider(use))) return true;
  final agreed = await showPalSheet<bool>(
    context,
    title: 'Before PAL looks at your photos',
    builder: (context) => PhotoConsent(
      use: use,
      onAgree: () => Navigator.pop(context, true),
      onRefuse: () => Navigator.pop(context, false),
      agreeLabel: agreeLabel,
      refuseLabel: 'Not now',
    ),
  );
  return agreed ?? false;
}
