import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/exercise/exercise_screen.dart';
import '../features/plan/day_screen.dart';
import '../features/plan/plan_screen.dart';
import '../features/progress/check_in_screen.dart';
import '../features/progress/compare_screen.dart';
import '../features/progress/photo_camera_screen.dart';
import '../features/progress/photo_screen.dart';
import '../features/progress/progress_screen.dart';
import '../features/scan/equipment_screen.dart';
import '../features/scan/scan_screen.dart';
import '../features/setup/setup_screen.dart';
import '../features/setup/welcome_screen.dart';
import '../features/today/today_screen.dart';
import '../features/workout/report_screen.dart';
import '../features/workout/workout_screen.dart';
import '../features/you/how_screen.dart';
import '../features/you/import_screen.dart';
import '../features/you/privacy_screen.dart';
import '../features/you/you_screen.dart';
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
    // Nobody gets past the first questions without a plan.
    redirect: (context, state) =>
        ref.read(profileProvider).onboarded ||
            const {
              '/welcome',
              '/setup',
              '/you/privacy',
            }.contains(state.matchedLocation)
        ? null
        : '/welcome',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => PalShell(shell: shell),
        branches: [
          tab('/today', const TodayScreen()),
          tab('/plan', const PlanScreen()),
          tab('/progress', const ProgressScreen()),
          tab('/you', const YouScreen()),
        ],
      ),
      full('/welcome', (_) => const WelcomeScreen()),
      full(
        '/setup',
        (state) => SetupScreen(
          from:
              SetupStep.values.asNameMap()[state.uri.queryParameters['from']] ??
              SetupStep.you,
        ),
      ),
      full(
        '/plan/day/:id',
        (state) => DayScreen(id: state.pathParameters['id']!),
      ),
      full('/progress/camera', (_) => const PhotoCameraScreen()),
      full(
        '/progress/photo/:id',
        (state) => PhotoScreen(id: int.parse(state.pathParameters['id']!)),
      ),
      full('/progress/compare', (_) => const CompareScreen()),
      full(
        '/progress/check-in/:id',
        (state) => CheckInScreen(id: int.parse(state.pathParameters['id']!)),
      ),
      full('/scan', (_) => const ScanScreen()),
      full(
        '/equipment/:id',
        (state) => EquipmentScreen(
          key: ValueKey(state.pathParameters['id']),
          id: state.pathParameters['id']!,
        ),
      ),
      full(
        '/workout',
        (state) =>
            WorkoutScreen(exerciseId: state.uri.queryParameters['exercise']),
      ),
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
      full('/you/privacy', (_) => const PrivacyScreen()),
      full('/you/import', (_) => const ImportScreen()),
      full('/you/how', (_) => const HowScreen()),
    ],
  );
}
