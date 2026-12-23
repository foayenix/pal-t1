import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../core/widgets/common.dart';

/// Tells the person when something failed that no screen took care of. Without
/// this a set could be lost on a full phone while the screen looks fine.
void watchForProblems() {
  PlatformDispatcher.instance.onError = (error, stack) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'PAL',
    ));
    final messenger = problemMessenger.currentState;
    if (messenger != null) showNoteOn(messenger, problemText(error));
    return true;
  };
}

final problemMessenger = GlobalKey<ScaffoldMessengerState>();

@visibleForTesting
String problemText(Object error) => switch (error) {
      DatabaseException() || FileSystemException() =>
        'That could not be saved. Check if your phone has free storage.',
      _ => 'That did not work. Please try again.',
    };
