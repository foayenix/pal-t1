import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/exercise/exercise_screen.dart';
import '../features/today/today_screen.dart';
import '../features/workout/report_screen.dart';
import '../features/workout/workout_screen.dart';
import '../providers/providers.dart';
import 'shell.dart';

/// Every screen of the app and its address.
GoRouter buildRouter(WidgetRef ref) {
  final root = GlobalKey<NavigatorState>();

  GoRoute full(String path, Widget Function(GoRouterState state) build) =>
      GoRoute(
        path: path,
        parentNavigatorKey: root,
        builder: (context, state) => build(state),
      );

  StatefulShellBranch tab(String path, Widget screen) => StatefulShellBranch(
        routes: [GoRoute(path: path, builder: (_, _) => screen)],
      );

  return GoRouter(
    navigatorKey: root,
    initialLocation: '/today',
    redirect: (context, state) =>
        ref.read(profileProvider).onboarded || state.matchedLocation == '/welcome'
            ? null
            : '/welcome',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => PalShell(shell: shell),
        branches: [
          tab('/today', const TodayScreen()),
          tab('/plan', const Scaffold()),
          tab('/progress', const Scaffold()),
          tab('/you', const Scaffold()),
        ],
      ),
      full('/workout', (_) => const WorkoutScreen()),
      full(
        '/workout/done/:id',
        (state) => ReportScreen(
          id: int.parse(state.pathParameters['id']!),
          justDone: true,
        ),
      ),
      full(
        '/history/:id',
        (state) => ReportScreen(id: int.parse(state.pathParameters['id']!)),
      ),
      full(
        '/exercise/:id',
        (state) => ExerciseScreen(id: state.pathParameters['id']!),
      ),
    ],
  );
}
