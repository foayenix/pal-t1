import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/common.dart';
import '../../models/equipment.dart';
import '../../providers/providers.dart';

/// All equipment by name, with what was scanned lately on top.
class EquipmentList extends ConsumerStatefulWidget {
  const EquipmentList({super.key, required this.onPick, this.header});

  final ValueChanged<Equipment> onPick;
  final Widget? header;

  @override
  ConsumerState<EquipmentList> createState() => _EquipmentListState();
}

class _EquipmentListState extends ConsumerState<EquipmentList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final recent = [
      for (final id in ref.watch(recentScansProvider).value ?? const [])
        ?library.equipmentById(id),
    ];
    final matches = [
      for (final equipment in library.equipment)
        if (equipment.matches(_query)) equipment,
    ];
    return ListView(
      padding: EdgeInsets.fromLTRB(
        pagePadding,
        4,
        pagePadding,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: [
        ?widget.header,
        TextField(
          onChanged: (value) => setState(() => _query = value.trim()),
          textInputAction: TextInputAction.search,
          style: context.text.bodyLarge,
          decoration: const InputDecoration(
            hintText: 'Search, for example "leg press"',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text(
              'Nothing found. Machines often have their name on a sticker. Try '
              'a word from it, or the muscle in the drawing.',
              style: context.text.bodyMedium,
            ),
          ),
        if (_query.isNotEmpty)
          for (final equipment in matches) _row(equipment)
        else ...[
          if (recent.isNotEmpty) ...[
            const SectionTitle('Lately', top: 24),
            for (final equipment in recent.take(4)) _row(equipment),
          ],
          for (final kind in EquipmentKind.values) ...[
            SectionTitle(kind.label, top: 24),
            for (final equipment in matches)
              if (equipment.kind == kind) _row(equipment),
          ],
        ],
      ],
    );
  }

  Widget _row(Equipment equipment) => InkWell(
        onTap: () => widget.onPick(equipment),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(equipment.name, style: context.text.titleMedium),
                    const SizedBox(height: 2),
                    Text(equipment.looks, style: context.text.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: context.pal.faint),
            ],
          ),
        ),
      );
}

/// Opens the list as a page of its own and returns what was picked.
Future<Equipment?> pickEquipment(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<Equipment>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Choose the equipment')),
          body: EquipmentList(
            onPick: (equipment) => Navigator.pop(context, equipment),
          ),
        ),
      ),
    );
