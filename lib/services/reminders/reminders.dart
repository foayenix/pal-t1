import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'reminder_plan.dart';

/// Hands reminders to the phone. It shows them at their time, whether PAL is
/// open or not.
abstract class Reminders {
  /// Called when someone taps a reminder.
  VoidCallback? onTap;

  /// Whether the phone lets PAL show anything.
  Future<bool> allowed();

  /// Asks the person, unless they answered before. Returns whether PAL may.
  Future<bool> ask();

  /// Opens the page of the phone's settings where that answer can change.
  Future<void> openSettings();

  /// Takes back every reminder, also those on the screen, and sets [next].
  Future<void> replace(List<Reminder> next);
}

class PhoneReminders extends Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  /// The last change, so that two never mix.
  Future<void> _last = Future.value();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _iPhone => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<void> _open() => _ready ??= _start().onError((error, stack) {
    // The next call tries again.
    _ready = null;
    Error.throwWithStackTrace(error!, stack);
  });

  Future<void> _start() => _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
      // Asking comes later, when the person turns reminders on.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
        // Someone who has PAL open sees what is next.
        defaultPresentBanner: false,
        defaultPresentSound: false,
      ),
    ),
    onDidReceiveNotificationResponse: (_) => onTap?.call(),
  );

  @override
  Future<bool> allowed() async {
    await _open();
    return Platform.isIOS
        ? (await _iPhone!.checkPermissions())?.isEnabled ?? false
        : await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> ask() async {
    await _open();
    return Platform.isIOS
        ? await _iPhone!.requestPermissions(alert: true, sound: true) ?? false
        : await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> openSettings() async {
    await _open();
    await _plugin.openAppNotificationSettings();
  }

  @override
  Future<void> replace(List<Reminder> next) =>
      _last = _last.catchError((_) {}).then((_) => _replace(next));

  Future<void> _replace(List<Reminder> next) async {
    await _open();
    await _plugin.cancelAll();
    for (final (i, reminder) in next.indexed) {
      // The moment in UTC is the same moment, and needs no list of time zones.
      final at = tz.TZDateTime.from(reminder.at, tz.UTC);
      if (!at.isAfter(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        id: i + 1,
        title: reminder.title,
        body: reminder.text,
        scheduledDate: at,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'training',
            'Training reminders',
            channelDescription: 'On training days, and after a missed one',
            // The whole text, also when it does not fit one line.
            styleInformation: BigTextStyleInformation(reminder.text),
          ),
          iOS: const DarwinNotificationDetails(threadIdentifier: 'training'),
        ),
        // Android may be up to an hour late with these. To be on time it wants
        // a permission that people have to find in the settings.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  /// What the phone still has to show. For the test on a phone.
  @visibleForTesting
  Future<List<String?>> waiting() async {
    await _open();
    return [
      for (final request in await _plugin.pendingNotificationRequests())
        request.title,
    ];
  }

  /// What the phone shows now. For the test on a phone.
  @visibleForTesting
  Future<List<String?>> shown() async => [
    for (final active in await _plugin.getActiveNotifications()) active.title,
  ];
}
