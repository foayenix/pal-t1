import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/pal_theme.dart';
import '../models/profile.dart';
import '../providers/providers.dart';
import 'problems.dart';
import 'router.dart';

class PalApp extends ConsumerStatefulWidget {
  const PalApp({super.key, required this.onReady});

  /// Called when the first screen has everything it shows.
  final VoidCallback onReady;

  @override
  ConsumerState<PalApp> createState() => _PalAppState();
}

class _PalAppState extends ConsumerState<PalApp> {
  late final _router = buildRouter(ref);
  late final _light = palTheme(Brightness.light);
  late final _dark = palTheme(Brightness.dark);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      if (ref.read(profileProvider).onboarded) {
        final (next, _) = await (
          ref.read(nextUpProvider.future),
          ref.read(activeWorkoutProvider.future),
        ).wait;
        if (next != null && mounted) {
          await (
            ref.read(dayTargetsProvider(next.day.id).future),
            ref.read(coachProvider.future),
          ).wait;
        }
      }
    } catch (_) {
      // The screen that needs the data reports it.
    } finally {
      widget.onReady();
      if (mounted) _remind();
    }
  }

  /// Keeps the phone's reminders in line with the plan and the log. Starts
  /// after the first page, which does not need it.
  void _remind() {
    final reminders = ref.read(servicesProvider).reminders;
    reminders.onTap = () {
      // Whoever is in the middle of a workout stays there.
      if (mounted && ref.read(activeWorkoutProvider).value == null) {
        _router.go('/today');
      }
    };
    ref.listenManual(remindersProvider, fireImmediately: true, (_, next) {
      if (next case AsyncData(:final value) when !next.isLoading) {
        unawaited(reminders.replace(value));
      }
    });
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(
      profileProvider.select((profile) => profile.appearance),
    );
    return MaterialApp.router(
      title: 'Point and Lift',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: switch (appearance) {
        AppearanceMode.system => ThemeMode.system,
        AppearanceMode.light => ThemeMode.light,
        AppearanceMode.dark => ThemeMode.dark,
      },
      scaffoldMessengerKey: problemMessenger,
      routerConfig: _router,
      builder: (context, child) =>
          // The camera plugin still draws with the old Material library.
          // ignore: deprecated_member_use
          MaterialUiCompatibilityBridge(
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: Theme.of(context).appBarTheme.systemOverlayStyle!,
              child: _Fit(child: child!),
            ),
          ),
    );
  }
}

/// Keeps lines short enough to read on a tablet or an unfolded phone, stops
/// very large text before it pushes the buttons off the screen, and does not
/// believe in impossible keyboards.
class _Fit extends StatelessWidget {
  const _Fit({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = min(media.size.width, 640.0);
    final scaler = media.textScaler.clamp(maxScaleFactor: 2);
    // An iPhone can report one for a moment, a billion pixels high or low:
    // https://github.com/flutter/flutter/issues/193343
    final keyboard = media.viewInsets.bottom;
    final wrong = keyboard < 0 || keyboard > media.size.height;
    return ColoredBox(
      color: context.pal.background,
      child: Center(
        child: SizedBox(
          width: width,
          height: double.infinity,
          child: MediaQuery(
            data: media.copyWith(
              size: Size(width, media.size.height),
              textScaler: scaler,
              viewInsets: wrong ? EdgeInsets.zero : null,
              padding: wrong ? media.viewPadding : null,
            ),
            child: Theme(
              data: withCalmHeadings(Theme.of(context), scaler),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
