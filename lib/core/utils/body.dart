import '../../models/profile.dart';
import 'format.dart';

const _inch = 2.54;

/// Everyone from the shortest adults to the tallest.
const lowestCm = 90.0;
const highestCm = 250.0;

({int feet, int inches}) feetFrom(double cm) {
  final inches = (cm / _inch).round();
  return (feet: inches ~/ 12, inches: inches % 12);
}

double cmFrom(int feet, int inches) => (feet * 12 + inches) * _inch;

/// Feet and inches for people who lift in pounds.
String heightText(double cm, WeightUnit unit) {
  if (unit == WeightUnit.kg) return '${cm.round()} cm';
  final (:feet, :inches) = feetFrom(cm);
  return '$feet ft $inches in';
}

/// Scales show one decimal, so more would be made up.
String bodyWeightText(double kg, WeightUnit unit) =>
    '${number(unit.fromKg(kg))} ${unit.label}';

/// Body mass index. It says how heavy someone is for their height, not what
/// that weight is made of.
double bodyMassIndex(double kg, double cm) => kg / (cm * cm / 10000);
