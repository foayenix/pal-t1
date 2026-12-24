import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/pal_theme.dart';
import '../utils/format.dart';
import 'common.dart';

/// Asks for a number: type it, or tap plus and minus. Returns null when the
/// sheet is closed without saving.
Future<double?> showNumberSheet(
  BuildContext context, {
  required String title,
  required double value,
  required double step,
  required String unit,
  String? note,
  double min = 0,
  double max = 999,
  bool decimals = true,
}) => showPalSheet<double>(
  context,
  title: title,
  builder: (context) => _NumberForm(
    value: value,
    step: step,
    unit: unit,
    note: note,
    min: min,
    max: max,
    decimals: decimals,
  ),
);

class _NumberForm extends StatefulWidget {
  const _NumberForm({
    required this.value,
    required this.step,
    required this.unit,
    required this.note,
    required this.min,
    required this.max,
    required this.decimals,
  });

  final double value;
  final double step;
  final String unit;
  final String? note;
  final double min;
  final double max;
  final bool decimals;

  @override
  State<_NumberForm> createState() => _NumberFormState();
}

class _NumberFormState extends State<_NumberForm> {
  late final _text = TextEditingController(text: _write(widget.value));

  String _write(double value) => number(value, digits: 2);

  double? get _value {
    final value = double.tryParse(_text.text.replaceAll(',', '.'));
    if (value == null || value < widget.min || value > widget.max) return null;
    return value;
  }

  void _add(double change) {
    final from = _value ?? widget.value;
    // Lands on whole steps, so 41 kg plus 2.5 becomes 42.5.
    final steps = from / widget.step;
    final next = change > 0
        ? ((steps + 1e-6).floor() + 1) * widget.step
        : ((steps - 1e-6).ceil() - 1) * widget.step;
    final value = next.clamp(widget.min, widget.max).toDouble();
    HapticFeedback.selectionClick();
    setState(() {
      _text.text = _write(value);
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    });
  }

  void _save() {
    final value = _value;
    if (value != null) Navigator.pop(context, value);
  }

  /// As large as the number still fits between the buttons.
  TextStyle _digits(BuildContext context, double width) {
    final style = context.text.displayLarge!;
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final line = TextPainter(
      text: TextSpan(
        text: _text.text,
        style: style.copyWith(fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // The cursor stands behind the last digit.
    final fits = (width - 6) / max(line.width, 1);
    line.dispose();
    return style.copyWith(fontSize: size * min(fits, 1));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          _StepButton(
            icon: Icons.remove,
            label: 'Less',
            onStep: () => _add(-1),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => MediaQuery.withNoTextScaling(
                child: TextField(
                  controller: _text,
                  textAlign: TextAlign.center,
                  style: _digits(context, box.maxWidth),
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: widget.decimals,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(widget.decimals ? '[0-9.,]' : '[0-9]'),
                    ),
                    LengthLimitingTextInputFormatter(6),
                  ],
                  onTap: () => _text.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _text.text.length,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
          ),
          _StepButton(icon: Icons.add, label: 'More', onStep: () => _add(1)),
        ],
      ),
      Text(
        widget.unit,
        textAlign: TextAlign.center,
        style: context.text.bodySmall,
      ),
      if (widget.note != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            widget.note!,
            textAlign: TextAlign.center,
            style: context.text.bodySmall,
          ),
        ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _value == null ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}

/// Repeats while it is held down.
class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.onStep,
  });

  final IconData icon;
  final String label;
  final VoidCallback onStep;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _repeat;

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    excludeSemantics: true,
    onTap: widget.onStep,
    child: Material(
      color: context.pal.control,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onStep,
        onLongPress: () => _repeat = Timer.periodic(
          const Duration(milliseconds: 110),
          (_) => widget.onStep(),
        ),
        onLongPressUp: _stop,
        onTapCancel: _stop,
        child: SizedBox.square(
          dimension: 68,
          child: Icon(widget.icon, size: 32),
        ),
      ),
    ),
  );
}
