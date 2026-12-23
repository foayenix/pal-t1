import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/pal_theme.dart';
import '../models/profile.dart';
import '../providers/providers.dart';
import 'router.dart';

class PalApp extends ConsumerStatefulWidget {
  const PalApp({super.key});

  @override
  ConsumerState<PalApp> createState() => _PalAppState();
}

class _PalAppState extends ConsumerState<PalApp> {
  late final _router = buildRouter(ref);
  late final _light = palTheme(Brightness.light);
  late final _dark = palTheme(Brightness.dark);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance =
        ref.watch(profileProvider.select((profile) => profile.appearance));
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
      routerConfig: _router,
      builder: (context, child) =>
          // The camera plugin still draws with the old Material library.
          // ignore: deprecated_member_use
          MaterialUiCompatibilityBridge(
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: Theme.of(context).appBarTheme.systemOverlayStyle!,
          child: child!,
        ),
      ),
    );
  }
}
