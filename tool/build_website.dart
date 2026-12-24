/// Lets the app work out what the website says about the lat pulldown:
///
///     flutter test tool/build_website.dart
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../test/screens/pulldown.dart';

void main() {
  test('writes $pulldownFile', () async {
    File(pulldownFile).writeAsStringSync(await pulldown());
  });
}
