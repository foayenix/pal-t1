import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/pal_theme.dart';
import '../core/widgets/body_map.dart';
import '../providers/providers.dart';
import '../services/pal_services.dart';
import 'pal_app.dart';

/// Opens the data, then shows the app.
class PalRoot extends StatefulWidget {
  const PalRoot({super.key, required this.open});

  final Future<PalServices> Function() open;

  /// Starts the app again from what is stored now. Used after a restore and
  /// after everything was deleted.
  static Future<void> restart(BuildContext context) =>
      context.findAncestorStateOfType<_PalRootState>()!._restart();

  @override
  State<PalRoot> createState() => _PalRootState();
}

class _PalRootState extends State<PalRoot> {
  PalServices? _services;
  bool _failed = false;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    // Keeps the launch screen up until there is something to show, instead of
    // an empty page in between.
    RendererBinding.instance.deferFirstFrame();
    unawaited(_open());
  }

  @override
  void dispose() {
    _show();
    super.dispose();
  }

  /// Takes the launch screen away, once.
  void _show() {
    if (_shown) return;
    _shown = true;
    RendererBinding.instance.allowFirstFrame();
  }

  Future<void> _open() async {
    try {
      final services = await widget.open();
      if (mounted) setState(() => _services = services);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'PAL',
          context: ErrorDescription('while opening the data'),
        ),
      );
      if (mounted) setState(() => _failed = true);
      _show();
    }
  }

  Future<void> _restart() async {
    final next = await _services!.reopened();
    if (mounted) setState(() => _services = next);
  }

  @override
  Widget build(BuildContext context) {
    final services = _services;
    if (services != null) {
      return ProviderScope(
        // A new key throws away everything the old scope remembered.
        key: ObjectKey(services),
        overrides: [servicesProvider.overrideWithValue(services)],
        retry: (_, _) => null,
        child: BodyDrawingsScope(
          drawings: services.drawings,
          child: PalApp(onReady: _show),
        ),
      );
    }
    final brightness = PlatformDispatcher.instance.platformBrightness;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: palTheme(brightness),
      home: Scaffold(
        body: _failed
            ? _OpenFailed(
                onRetry: () {
                  setState(() => _failed = false);
                  unawaited(_open());
                },
              )
            : null,
      ),
    );
  }
}

class _OpenFailed extends StatelessWidget {
  const _OpenFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'PAL could not open your data',
            style: context.text.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Your workouts and photos are still on this phone. Free up some '
            'storage or restart the phone, then try again. Do not delete '
            'the app, because that deletes your data too.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
