import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pal_app/models/check_in.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/photo.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import '../helpers.dart';

RecognitionApi _api(Future<http.Response> Function(http.Request) handler) =>
    RecognitionApi(
      baseUrl: 'https://pal.test',
      installId: () async => 'abc',
      library: library,
      client: MockClient(handler),
    );

RecognitionApi _answering(Object json, {int status = 200}) =>
    _api((_) async => http.Response(jsonEncode(json), status));

final _image = Uint8List.fromList([1, 2, 3]);

void main() {
  test('sends the photo with the install id and nothing else', () async {
    late http.Request sent;
    await _api((request) async {
      sent = request;
      return http.Response(
        jsonEncode({
          'match': 'sure',
          'equipment': ['leg_press'],
        }),
        200,
      );
    }).identify(_image);
    expect(sent.url.toString(), 'https://pal.test/v1/equipment');
    expect(sent.headers['x-pal-install'], 'abc');
    expect(jsonDecode(sent.body), {'image': 'AQID'});
  });

  test('a clear answer', () async {
    final result = await _answering({
      'match': 'sure',
      'equipment': ['leg_press'],
    }).identify(_image);
    expect(result.match, ScanMatch.sure);
    expect(result.equipmentIds, ['leg_press']);
  });

  test('ids the app does not know are dropped', () async {
    final result = await _answering({
      'match': 'maybe',
      'equipment': ['flux_capacitor', 'leg_press'],
    }).identify(_image);
    expect(result.equipmentIds, ['leg_press']);
    final nothing = await _answering({
      'match': 'sure',
      'equipment': ['flux_capacitor'],
    }).identify(_image);
    expect(nothing.match, ScanMatch.none);
  });

  test('equipment outside the library keeps its name', () async {
    final result = await _answering({
      'match': 'none',
      'equipment': <String>[],
      'other': 'Vertical climber',
    }).identify(_image);
    expect(result.match, ScanMatch.other);
    expect(result.otherName, 'Vertical climber');
  });

  test('a photo review only counts when the photos can be compared', () async {
    final pair = PhotoPair(Pose.front, _image, _image);
    final answer = {
      'comparable': true,
      'tip': 'Stand at the same distance.',
      'areas': [
        {'area': 'chest', 'change': 'more'},
        {'area': 'wings', 'change': 'more'},
        {'area': 'arms', 'change': 'huge'},
      ],
    };
    final review = await _answering(answer).compare([pair], days: 60);
    expect(review.changes, {
      MuscleGroup.chest: Change.more,
      MuscleGroup.arms: Change.unsure,
    });
    final useless = await _answering({...answer, 'comparable': false})
        .compare([pair], days: 60);
    expect(useless.changes, isEmpty);
    expect(useless.tip, isNotEmpty);
  });

  test('every failure becomes a message the person can act on', () async {
    Future<RecognitionProblem> problem(RecognitionApi api) async {
      try {
        await api.identify(_image);
      } on RecognitionException catch (error) {
        return error.problem;
      }
      fail('expected a failure');
    }

    expect(
      await problem(_answering({}, status: 429)),
      RecognitionProblem.limit,
    );
    expect(
      await problem(_answering({}, status: 500)),
      RecognitionProblem.failed,
    );
    expect(
      await problem(_api((_) async => throw const SocketException('down'))),
      RecognitionProblem.offline,
    );
    expect(
      await problem(_api((_) async => http.Response('<html>', 200))),
      RecognitionProblem.failed,
    );
  });

  test('without an address the camera answer is off', () {
    final api = RecognitionApi(
      baseUrl: '',
      installId: () async => 'abc',
      library: library,
    );
    expect(api.available, isFalse);
    expect(() => api.identify(_image), throwsA(isA<RecognitionException>()));
  });

  test('a photo only travels encrypted', () {
    bool available(String address) => RecognitionApi(
      baseUrl: address,
      installId: () async => 'abc',
      library: library,
    ).available;
    expect(available('https://pal.test'), isTrue);
    expect(available('http://pal.test'), isFalse);
    expect(available('pal.test'), isFalse);
    // The computer that PAL is being developed on, seen from an emulator.
    expect(available('http://10.0.2.2:8787'), isTrue);
  });
}
