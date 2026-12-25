import 'package:material_ui/material_ui.dart';

import '../theme/pal_theme.dart';

/// Space between the screen edge and everything on it.
const pagePadding = 20.0;

/// Whether text is set so large that two columns do not fit on a phone.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 21;

/// Lets a screen reader go through [child] text by text. Flutter otherwise joins
/// all the text in a column, and reads it before the titles in between.
class OneByOne extends StatelessWidget {
  const OneByOne({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, explicitChildNodes: true, child: child);
}

/// Text with a picture next to it, or below it when text is very large. On a
/// narrow phone the picture shrinks, so that a title stays on two lines.
class WithPicture extends StatelessWidget {
  const WithPicture({super.key, required this.text, required this.picture});

  final Widget text;
  final Widget picture;

  @override
  Widget build(BuildContext context) => OneByOne(
    child: largeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [text, const SizedBox(height: 14), picture],
          )
        : LayoutBuilder(
            builder: (context, box) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: text),
                const SizedBox(width: 14),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * .37),
                  child: FittedBox(fit: BoxFit.scaleDown, child: picture),
                ),
              ],
            ),
          ),
  );
}

/// The start of a group of content.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.top = 32});

  final String title;
  final Widget? action;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            header: true,
            child: Text(title, style: context.text.titleLarge),
          ),
        ),
        ?action,
      ],
    ),
  );
}

/// A raised area for something that stands on its own.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Material(
      color: color ?? context.pal.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// A remark from PAL: why something is the way it is, or what to watch.
class Remark extends StatelessWidget {
  const Remark(
    this.text, {
    super.key,
    this.icon,
    this.caution = false,
    this.action,
  });

  final String text;
  final IconData? icon;
  final bool caution;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Panel(
      color: caution ? c.cautionWash : c.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1, right: 12),
                child: Icon(
                  icon ?? Icons.info_outline,
                  size: 21,
                  color: caution ? c.caution : c.soft,
                ),
              ),
              Expanded(child: Text(text, style: context.text.bodyMedium)),
            ],
          ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(left: 21, top: 2),
              child: action,
            ),
        ],
      ),
    );
  }
}

/// A row to pick one answer, or several, from a list.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.detail,
    this.multiple = false,
    this.trailing,
  });

  final String title;
  final String? detail;
  final bool selected;
  final bool multiple;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Semantics(
      selected: multiple ? null : selected,
      checked: multiple ? selected : null,
      inMutuallyExclusiveGroup: multiple ? null : true,
      button: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: selected ? c.accentWash : c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? c.accent : c.line,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: context.text.titleMedium),
                        if (detail != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(detail!, style: context.text.bodySmall),
                          ),
                      ],
                    ),
                  ),
                  if (trailing != null)
                    trailing!
                  else if (selected)
                    Icon(Icons.check_circle, color: c.accentText)
                  else
                    Icon(
                      multiple
                          ? Icons.add_circle_outline
                          : Icons.circle_outlined,
                      color: c.faint,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Switches between a few views or values.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.control,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final value in values)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                inMutuallyExclusiveGroup: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: value == selected
                          ? c.raised
                          : c.raised.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    // Shrinks rather than breaking a word.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label(value),
                        style: context.text.labelMedium?.copyWith(
                          color: value == selected ? c.ink : c.soft,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A small word next to a name, such as "Compound".
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.icon, this.good = false});

  final String text;
  final IconData? icon;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final color = good ? c.good : c.soft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: good ? c.goodWash : c.control,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(icon, size: 15, color: color),
            ),
          Flexible(
            child: Text(
              text,
              style: context.text.labelSmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// A button that can be on or off, in a group of which several can be on.
class ToggleChip extends StatelessWidget {
  const ToggleChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Semantics(
      button: true,
      checked: selected,
      child: Material(
        color: selected ? c.ink : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? c.ink : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: context.text.labelMedium?.copyWith(
                      color: selected ? c.background : c.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What to show when there is nothing yet, with the way forward.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.title,
    required this.text,
    this.action,
  });

  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleMedium),
        const SizedBox(height: 4),
        Text(text, style: context.text.bodySmall),
        if (action != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: action),
      ],
    ),
  );
}

/// Shows [child] in a sheet that grows with its content and scrolls when it
/// does not fit.
Future<T?> showPalSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(pagePadding, 0, pagePadding, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(title, style: context.text.headlineSmall),
          ),
          const SizedBox(height: 14),
          builder(context),
        ],
      ),
    ),
  ),
);

/// Asks before something that cannot be undone.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  bool danger = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Cancel', style: TextStyle(color: context.pal.ink)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            yes,
            style: TextStyle(
              color: danger ? context.pal.danger : context.pal.accentText,
            ),
          ),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// Says [text] at the bottom of the page. It shows above what is in the page's
/// bottomNavigationBar, so that is where the main button belongs.
void showNote(BuildContext context, String text, {VoidCallback? undo}) =>
    showNoteOn(ScaffoldMessenger.of(context), text, undo: undo);

void showNoteOn(
  ScaffoldMessengerState messenger,
  String text, {
  VoidCallback? undo,
}) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(text),
      persist: false,
      // The usual four seconds are too short for more than one line.
      duration: Duration(milliseconds: 2500 + 50 * text.length),
      action: undo == null
          ? null
          : SnackBarAction(label: 'Undo', onPressed: undo),
    ),
  );

/// A number with a minus and a plus next to it.
class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
  });

  final String label;
  final String value;

  /// Null when it cannot go lower or higher.
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String hint, VoidCallback? onTap) =>
        IconButton(
          tooltip: '$hint, $label',
          onPressed: onTap,
          icon: Icon(icon, size: 24),
          style: IconButton.styleFrom(
            backgroundColor: context.pal.control,
            fixedSize: const Size.square(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
    final name = Text(label, style: context.text.titleMedium);
    final large = largeText(context);
    final stepper = [
      button(Icons.remove, 'Less', onLess),
      SizedBox(
        width: large ? 130 : 92,
        child: Text(
          value,
          textAlign: TextAlign.center,
          style: context.text.column,
        ),
      ),
      button(Icons.add, 'More', onMore),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                name,
                const SizedBox(height: 6),
                Row(children: stepper),
              ],
            )
          : Row(
              children: [
                Expanded(child: name),
                ...stepper,
              ],
            ),
    );
  }
}
