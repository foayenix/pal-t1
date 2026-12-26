import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/body.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/number_sheet.dart';
import '../../models/profile.dart';

/// Where someone types what PAL calls them.
class NameField extends StatefulWidget {
  const NameField({
    super.key,
    required this.name,
    required this.onChanged,
    this.onDone,
  });

  final String name;
  final ValueChanged<String> onChanged;

  /// Set where typing is all there is to do. The keyboard is open then.
  final VoidCallback? onDone;

  @override
  State<NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<NameField> {
  late final _text = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    autofocus: widget.onDone != null,
    textCapitalization: TextCapitalization.words,
    textInputAction: TextInputAction.done,
    autofillHints: const [AutofillHints.givenName],
    inputFormatters: [LengthLimitingTextInputFormatter(24)],
    style: context.text.bodyLarge,
    decoration: const InputDecoration(hintText: 'What should PAL call you?'),
    onChanged: (text) => widget.onChanged(text.trim()),
    onSubmitted: (_) => widget.onDone?.call(),
  );
}

/// Asks for a name. Returns an empty one when it was cleared, and null when the
/// sheet was closed.
Future<String?> askName(BuildContext context, String name) {
  var typed = name;
  return showPalSheet<String>(
    context,
    title: 'Your name',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NameField(
          name: name,
          onChanged: (text) => typed = text,
          onDone: () => Navigator.pop(context, typed),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () => Navigator.pop(context, typed),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

/// Asks for a body weight and returns it in kg.
Future<double?> askWeight(
  BuildContext context, {
  required String title,
  required double? kg,
  required WeightUnit unit,
}) async {
  final metric = unit == WeightUnit.kg;
  final value = await showNumberSheet(
    context,
    title: title,
    value: double.parse(unit.fromKg(kg ?? 75).toStringAsFixed(1)),
    step: metric ? .1 : .2,
    unit: unit.label,
    min: metric ? 25 : 55,
    max: metric ? 350 : 770,
  );
  return value == null ? null : unit.toKg(value);
}

/// Asks for a height and returns it in cm, or 0 to forget the one PAL has.
Future<double?> askHeight(
  BuildContext context, {
  required double? cm,
  required WeightUnit unit,
}) => showPalSheet<double>(
  context,
  title: 'Your height',
  builder: (_) => _HeightForm(
    cm: cm ?? 175,
    metric: unit == WeightUnit.kg,
    known: cm != null,
  ),
);

class _HeightForm extends StatefulWidget {
  const _HeightForm({
    required this.cm,
    required this.metric,
    required this.known,
  });

  final double cm;
  final bool metric;
  final bool known;

  @override
  State<_HeightForm> createState() => _HeightFormState();
}

class _HeightFormState extends State<_HeightForm> {
  late double _cm = widget.cm;
  late bool _metric = widget.metric;

  void _add(double cm) =>
      setState(() => _cm = (_cm + cm).clamp(lowestCm, highestCm).toDouble());

  @override
  Widget build(BuildContext context) {
    final (:feet, :inches) = feetFrom(_cm);
    final lowest = _cm <= lowestCm;
    final highest = _cm >= highestCm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Segmented(
          values: const [true, false],
          selected: _metric,
          label: (metric) => metric ? 'Centimetres' : 'Feet and inches',
          onChanged: (metric) => setState(() => _metric = metric),
        ),
        const SizedBox(height: 14),
        Text(
          _metric ? '${_cm.round()} cm' : '$feet ft $inches in',
          textAlign: TextAlign.center,
          style: context.text.figure,
        ),
        Slider(
          value: _cm,
          min: lowestCm,
          max: highestCm,
          label: _metric ? '${_cm.round()} cm' : '$feet ft $inches in',
          onChanged: (cm) => setState(
            () => _cm = _metric
                ? cm.roundToDouble()
                : cmFrom(0, (cm / 2.54).round()).clamp(lowestCm, highestCm),
          ),
        ),
        StepperRow(
          label: _metric ? 'One centimetre' : 'One inch',
          value: '',
          onLess: lowest ? null : () => _add(_metric ? -1 : -2.54),
          onMore: highest ? null : () => _add(_metric ? 1 : 2.54),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _metric ? _cm.roundToDouble() : cmFrom(feet, inches),
          ),
          child: const Text('Save'),
        ),
        if (widget.known)
          TextButton(
            onPressed: () => Navigator.pop(context, 0.0),
            child: const Text('Remove my height'),
          ),
      ],
    );
  }
}

/// What the number is worth. For someone who lifts, that is not much.
Future<void> explainBmi(BuildContext context, double bmi) => showPalSheet<void>(
  context,
  title: 'BMI ${number(bmi)}',
  builder: (context) => Text(
    'Your weight in kilograms, divided by your height in metres twice. For '
    'most adults, 18.5 to 25 counts as a healthy weight.\n\n'
    'It cannot tell muscle from fat. Someone who has lifted for years can be '
    'above 25 with little fat, so do not train towards this number. Your '
    'photos and your lifts show more.\n\n'
    'PAL changes nothing in your plan because of it.',
    style: context.text.bodyMedium,
  ),
);
