import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/pal_theme.dart';
import '../core/widgets/reticle.dart';
import '../providers/providers.dart';

/// The four tabs with the scan button between them.
class PalShell extends ConsumerStatefulWidget {
  const PalShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<PalShell> createState() => _PalShellState();
}

class _PalShellState extends ConsumerState<PalShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(todayProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _open(int index) => widget.shell.goBranch(
        index,
        initialLocation: index == widget.shell.currentIndex,
      );

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final current = widget.shell.currentIndex;
    Widget tab(int index, IconData icon, IconData active, String label) =>
        Expanded(
          child: _Tab(
            icon: index == current ? active : icon,
            label: label,
            selected: index == current,
            onTap: () => _open(index),
          ),
        );
    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                tab(0, Icons.fitness_center, Icons.fitness_center, 'Today'),
                tab(1, Icons.calendar_view_week_outlined,
                    Icons.calendar_view_week, 'Plan'),
                Expanded(child: _ScanButton(onTap: () => context.push('/scan'))),
                tab(2, Icons.insights, Icons.insights, 'Progress'),
                tab(3, Icons.person_outline, Icons.person, 'You'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.pal.ink : context.pal.soft;
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        onTap: onTap,
        radius: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 25),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: context.text.labelSmall?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Semantics(
      button: true,
      label: 'Scan equipment',
      excludeSemantics: true,
      child: Center(
        heightFactor: 1,
        child: Material(
          color: c.accent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: PalMark(
                size: 32,
                corners: c.onAccent,
                plate: c.onAccent,
                hole: c.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
