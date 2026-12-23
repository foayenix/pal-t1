enum EquipmentKind {
  free('Free weights'),
  bench('Benches'),
  rack('Racks'),
  machine('Machines'),
  cable('Cables'),
  body('Bodyweight'),
  cardio('Cardio');

  const EquipmentKind(this.label);

  final String label;
}

/// One kind of gym equipment PAL can recognise and explain.
class Equipment {
  const Equipment({
    required this.id,
    required this.name,
    required this.aka,
    required this.kind,
    required this.home,
    required this.covers,
    required this.looks,
    required this.setup,
    required this.safety,
  });

  factory Equipment.fromJson(Map<String, dynamic> json) => Equipment(
        id: json['id'] as String,
        name: json['name'] as String,
        aka: List<String>.from(json['aka'] as List? ?? const []),
        kind: EquipmentKind.values.byName(json['kind'] as String),
        home: json['home'] as bool? ?? false,
        covers: List<String>.from(json['covers'] as List? ?? const []),
        looks: json['looks'] as String,
        setup: List<String>.from(json['setup'] as List),
        safety: json['safety'] as String,
      );

  final String id;
  final String name;
  final List<String> aka;
  final EquipmentKind kind;

  /// Shown first when someone lists what they have at home.
  final bool home;

  /// Other equipment this can stand in for, such as an adjustable bench for a
  /// flat one.
  final List<String> covers;
  final String looks;
  final List<String> setup;
  final String safety;

  bool matches(String query) => matchesWords(query, [name, ...aka, kind.label]);
}

/// True when every word of [query] starts a word somewhere in [texts].
bool matchesWords(String query, Iterable<String> texts) {
  final words = texts
      .expand((text) => text.toLowerCase().split(RegExp(r'[^a-z0-9]+')))
      .toList();
  return query
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((part) => part.isNotEmpty)
      .every((part) => words.any((word) => word.startsWith(part)));
}
