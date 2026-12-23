import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/common.dart';
import 'lifts_view.dart';
import 'log_view.dart';
import 'photos_view.dart';
import 'weight_view.dart';

enum _View {
  photos('Photos'),
  lifts('Lifts'),
  weight('Weight'),
  log('Log');

  const _View(this.label);

  final String label;
}

/// Everything that shows change: photos, lifts, body weight and the log.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  _View _view = _View.photos;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    pagePadding, 18, pagePadding, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child:
                          Text('Progress', style: context.text.headlineLarge),
                    ),
                    const SizedBox(height: 14),
                    Segmented(
                      values: _View.values,
                      selected: _view,
                      label: (view) => view.label,
                      onChanged: (view) => setState(() => _view = view),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (_view) {
                  _View.photos => const PhotosView(),
                  _View.lifts => const LiftsView(),
                  _View.weight => const WeightView(),
                  _View.log => const LogView(),
                },
              ),
            ],
          ),
        ),
      );
}
