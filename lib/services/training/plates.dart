import '../../models/profile.dart';

/// What to put on each side of a barbell, heaviest plate first.
class PlateLoad {
  const PlateLoad(this.bar, this.perSide, this.short);

  /// The weight of the bar itself, in the person's unit.
  final double bar;
  final List<double> perSide;

  /// What is still missing in total when no plates add up to the weight.
  final double short;
}

const _kgPlates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
const _lbPlates = [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];

double standardBar(WeightUnit unit) => unit == WeightUnit.kg ? 20 : 45;

/// Splits [total] over a standard bar. Null when the bar alone is heavier.
PlateLoad? platesFor(double total, WeightUnit unit) {
  final bar = standardBar(unit);
  if (total < bar - .01) return null;
  final plates = <double>[];
  var left = (total - bar) / 2;
  for (final plate in unit == WeightUnit.kg ? _kgPlates : _lbPlates) {
    while (left >= plate - .01) {
      plates.add(plate);
      left -= plate;
    }
  }
  return PlateLoad(bar, plates, left > .05 ? left * 2 : 0);
}
