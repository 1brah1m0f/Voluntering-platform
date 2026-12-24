import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'model.dart';

class Reminder {
  const Reminder(this.opportunityId, this.at, this.title, this.body);
  final String opportunityId;
  final DateTime at;
  final String title;
  final String body;
}

/// 7, 3 and 1 day before each deadline, at 10 in the morning.
List<Reminder> planReminders(Iterable<Opportunity> list, DateTime now) => [
  for (final o in list.where((o) => !o.alwaysOpen))
    for (final days in const [7, 3, 1])
      if (DateTime(o.deadline.year, o.deadline.month, o.deadline.day - days, 10) case final at when at.isAfter(now))
        Reminder(o.id, at, days == 1 ? 'Sabah bağlanır' : 'Bağlanmasına $days gün qalıb', o.title),
];

/// Notifications of the phone itself, so they also come without internet.
abstract class Reminders {
  /// [onOpen] gets the id of the opening whose notification was tapped.
  Future<void> start(void Function(String id) onOpen);

  /// Asks the phone's permission if needed; false when it is refused.
  Future<bool> allow();

  /// Replaces everything planned before.
  Future<void> plan(List<Reminder> reminders);
}

class PhoneReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<void> start(void Function(String id) onOpen) async {
    void open(NotificationResponse? response) {
      final id = response?.payload;
      if (id != null && id.isNotEmpty) onOpen(id);
    }

    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
      onDidReceiveNotificationResponse: open,
    );
    // The app was closed and a notification opened it.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) open(launch!.notificationResponse);
  }

  @override
  Future<bool> allow() async {
    try {
      return await _android?.requestNotificationsPermission() ?? false;
    } on PlatformException {
      // The question is already on the screen.
      return false;
    }
  }

  @override
  Future<void> plan(List<Reminder> reminders) async {
    await _plugin.cancelAllPendingNotifications();
    for (final (i, r) in reminders.indexed) {
      await _plugin.zonedSchedule(
        id: i,
        title: r.title,
        body: r.body,
        payload: r.opportunityId,
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        // Some minutes of delay don't matter, and exact alarms need one more permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'deadlines',
            'Son tarixlər',
            channelDescription: 'Siyahındakı fürsətlərin bağlanmasına 7, 3 və 1 gün qalanda',
            importance: Importance.high,
            priority: Priority.high,
            color: Color(0xFF003B95),
          ),
        ),
      );
    }
  }
}
