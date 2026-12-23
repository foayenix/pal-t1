import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';
import '../camera/photo_consent.dart';
import 'you_screen.dart';

/// The permissions to send photos, and the whole privacy policy.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(servicesProvider);
    final text = services.privacy;
    final onboarded = ref.watch(profileProvider.select((p) => p.onboarded));

    Widget permission(PhotoUse use, String title, String detail) => SwitchRow(
          title: title,
          detail: detail,
          value: ref.watch(photoConsentProvider(use)),
          // Agreeing always goes past the explanation. Taking it back does not.
          onChanged: (on) => on
              ? askPhotoConsent(context, ref, use, agreeLabel: 'I agree')
              : setPhotoConsent(ref, use, on: false),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          pagePadding,
          4,
          pagePadding,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          if (onboarded && services.api.available)
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  permission(
                    PhotoUse.equipment,
                    'Send equipment photos',
                    'To let AI say what it is',
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  permission(
                    PhotoUse.progress,
                    'Send progress photos',
                    'To let AI fill in a check-in, when you ask for it',
                  ),
                ],
              ),
            ),
          for (final section in text.sections) ...[
            SectionTitle(section.title, top: 26),
            for (final line in section.text)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(line, style: context.text.bodyMedium),
              ),
          ],
          const SizedBox(height: 14),
          Text(
            'This text is from ${shortDate(text.updated)}.',
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }
}
