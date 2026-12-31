import 'package:material_ui/material_ui.dart';

import '../theme/pal_theme.dart';
import 'common.dart';

/// Rows that belong together, with a line between them.
class RowGroup extends StatelessWidget {
  const RowGroup(this.rows, {super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          row,
        ],
      ],
    ),
  );
}

/// A row that opens something, with the current answer at the end.
class LinkRow extends StatelessWidget {
  const LinkRow({
    super.key,
    required this.title,
    required this.onTap,
    this.value,
    this.detail,
    this.danger = false,
  });

  final String title;
  final String? value;
  final String? detail;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final answer = value == null
        ? null
        : Text(value!, style: context.text.bodyMedium?.copyWith(color: c.soft));
    final large = largeText(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.text.titleMedium?.copyWith(
                          color: danger ? c.danger : null,
                        ),
                      ),
                      if (detail != null)
                        Text(detail!, style: context.text.bodySmall),
                      if (large && answer != null) answer,
                    ],
                  ),
                ),
                if (!large && answer != null)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: answer,
                    ),
                  ),
                if (!danger) Icon(Icons.chevron_right, color: c.faint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Something that is on or off.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.detail,
  });

  final String title;
  final String? detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleMedium),
                  if (detail != null)
                    Text(detail!, style: context.text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}
