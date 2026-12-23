import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on, for screens someone looks at without touching them.
void keepAwake(bool on) =>
    WakelockPlus.toggle(enable: on).catchError((Object _) {}).ignore();
