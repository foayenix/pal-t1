import 'dart:convert';

/// The privacy policy, from the same file the website shows.
class PrivacyText {
  const PrivacyText({required this.updated, required this.sections});

  /// [publisher] and [email] are set when the app is built.
  factory PrivacyText.parse(
    String json, {
    required String publisher,
    required String email,
  }) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    String fill(Object? text) => (text! as String)
        .replaceAll(
          '{publisher}',
          publisher.isEmpty
              ? 'the publisher named in the app store'
              : publisher,
        )
        .replaceAll(
          '{email}',
          email.isEmpty ? 'the address on PAL\'s page in the app store' : email,
        );
    return PrivacyText(
      updated: DateTime.parse(data['updated'] as String),
      sections: [
        for (final section in data['sections'] as List)
          (
            title: fill((section as Map)['title']),
            text: [for (final line in section['text'] as List) fill(line)],
          ),
      ],
    );
  }

  final DateTime updated;
  final List<({String title, List<String> text})> sections;

  /// Whether a permission given at [agreedAt] was for the current text.
  bool covers(DateTime? agreedAt) =>
      agreedAt != null && !agreedAt.isBefore(updated);
}
