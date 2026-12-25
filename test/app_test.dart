import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/app/problems.dart';
import 'package:pal_app/core/build.dart';

import 'helpers.dart';

void main() {
  test('the version on the You tab is the one in pubspec.yaml', () {
    final version = RegExp(
      r'^version: (\S+)\+\d+$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(palVersion, version);
  });

  test('a failed save tells to check the storage', () async {
    final database = await openTestDatabase();
    addTearDown(database.close);
    final error = await database
        .execute('INSERT INTO nothing VALUES (1)')
        .then<Object?>((_) => null, onError: (Object error) => error);
    expect(problemText(error!), contains('free storage'));
    expect(
      problemText(const FileSystemException('Disk full')),
      contains('free storage'),
    );
    expect(
      problemText(StateError('Something else')),
      isNot(contains('storage')),
    );
  });
}
