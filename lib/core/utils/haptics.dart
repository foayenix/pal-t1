import 'package:flutter/services.dart';

/// A light tap, to confirm something without looking.
void tapFeedback() => HapticFeedback.lightImpact().ignore();

/// Three vibrations, enough to notice with the phone on a bench.
Future<void> buzz() async {
  for (var i = 0; i < 3; i++) {
    await HapticFeedback.vibrate();
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }
}
