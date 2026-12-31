import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/pal_root.dart';
import 'app/problems.dart';
import 'core/licences.dart';
import 'services/pal_services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  watchForProblems();
  registerLicences();
  unawaited(
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
  );
  runApp(const PalRoot(open: PalServices.open));
}
