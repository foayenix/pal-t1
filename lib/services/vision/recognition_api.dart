import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../models/check_in.dart';
import '../../models/library.dart';
import '../../models/muscle.dart';
import '../../models/photo.dart';

enum ScanMatch {
  /// One clear answer.
  sure,

  /// A few options that the person has to choose from.
  maybe,

  /// Gym equipment that is not in PAL's library.
  other,

  /// No equipment in the picture.
  none,
}

class ScanResult {
  const ScanResult(this.match, this.equipmentIds, {this.otherName});

  final ScanMatch match;

  /// Best guess first.
  final List<String> equipmentIds;
  final String? otherName;
}

/// Two photos of the same pose, already made small.
class PhotoPair {
  const PhotoPair(this.pose, this.before, this.after);

  final Pose pose;
  final Uint8List before;
  final Uint8List after;
}

class PhotoReview {
  const PhotoReview({
    required this.comparable,
    required this.tip,
    required this.changes,
  });

  /// False when light, distance or pose differ too much to say anything.
  final bool comparable;

  /// How to take a better photo next time, or empty.
  final String tip;
  final Map<MuscleGroup, Change> changes;
}

enum RecognitionProblem {
  offline('No connection. Check your internet and try again.'),
  limit('You reached today\'s limit. Choose the equipment by hand for now.'),
  failed('That did not work. Try again, or choose by hand.');

  const RecognitionProblem(this.message);

  final String message;
}

class RecognitionException implements Exception {
  const RecognitionException(this.problem);

  final RecognitionProblem problem;
}

/// Sends photos to PAL's own server, which asks the AI and keeps nothing.
///
/// The address is set when the app is built, with
/// `--dart-define=PAL_API_URL=https://...`. Without one, [available] is false
/// and the app offers the list instead of the camera answer.
class RecognitionApi {
  RecognitionApi({
    required this.baseUrl,
    required this.installId,
    required this.library,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final Future<String> Function() installId;
  final Library library;
  final http.Client _client;

  static const _timeout = Duration(seconds: 45);

  /// A photo never travels without encryption, except to a server on the
  /// computer that PAL is being developed on.
  bool get available {
    final address = Uri.tryParse(baseUrl);
    if (address == null) return false;
    return address.isScheme('https') ||
        address.isScheme('http') &&
            const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(address.host);
  }

  Future<ScanResult> identify(Uint8List jpeg) async {
    final json = await _post('/v1/equipment', {'image': base64Encode(jpeg)});
    final ids = [
      for (final id in json['equipment'] as List? ?? const [])
        if (library.equipmentById('$id') != null) '$id',
    ];
    final other = json['other'] as String?;
    final match = switch (json['match']) {
      'sure' when ids.isNotEmpty => ScanMatch.sure,
      'sure' || 'maybe' when ids.isNotEmpty => ScanMatch.maybe,
      _ when other != null && other.isNotEmpty => ScanMatch.other,
      _ => ScanMatch.none,
    };
    return ScanResult(match, ids, otherName: other);
  }

  Future<PhotoReview> compare(
    List<PhotoPair> pairs, {
    required int days,
  }) async {
    final json = await _post('/v1/check-in', {
      'days': days,
      'pairs': [
        for (final pair in pairs)
          {
            'pose': pair.pose.name,
            'before': base64Encode(pair.before),
            'after': base64Encode(pair.after),
          },
      ],
    });
    final comparable = json['comparable'] == true;
    return PhotoReview(
      comparable: comparable,
      tip: json['tip'] as String? ?? '',
      changes: {
        if (comparable)
          for (final area in json['areas'] as List? ?? const [])
            if (area case {
              'area': final String area,
              'change': final String change,
            })
              ?MuscleGroup.byName(area): Change.values.firstWhere(
                (value) => value.name == change,
                orElse: () => Change.unsure,
              ),
      },
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> body,
  ) async {
    if (!available) {
      throw const RecognitionException(RecognitionProblem.failed);
    }
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: {
              'content-type': 'application/json',
              'x-pal-install': await installId(),
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
      if (response.statusCode == 429) {
        throw const RecognitionException(RecognitionProblem.limit);
      }
      if (response.statusCode != 200) {
        throw const RecognitionException(RecognitionProblem.failed);
      }
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on RecognitionException {
      rethrow;
    } on SocketException {
      throw const RecognitionException(RecognitionProblem.offline);
    } on http.ClientException {
      throw const RecognitionException(RecognitionProblem.offline);
    } on TimeoutException {
      throw const RecognitionException(RecognitionProblem.offline);
    } on FormatException {
      throw const RecognitionException(RecognitionProblem.failed);
    }
  }
}
