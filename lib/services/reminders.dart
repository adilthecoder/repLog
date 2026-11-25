import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../data/store.dart';
import '../domain/models.dart';

class Reminders {
  final plugin = FlutterLocalNotificationsPlugin();
  bool ready = false;
  String? initialPayload;
  void Function(String)? onTap;
  Future<void> initialize() async {
    tzdata.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) onTap?.call(r.payload!);
      },
    );
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      initialPayload = launch?.notificationResponse?.payload;
    }
    ready = true;
  }

  Future<bool> permission() async =>
      await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission() ??
      false;
  Future<void> refresh(LogStore store) async {
    if (!ready) return;
    await plugin.cancelAll();
    var id = 1;
    final now = tz.TZDateTime.now(tz.local);
    Future<void> schedule(
      DateTime date,
      String title,
      String body,
      String payload,
    ) async {
      final when = tz.TZDateTime(
        tz.local,
        date.year,
        date.month,
        date.day,
        date.hour,
        date.minute,
      );
      if (!when.isAfter(now)) return;
      await plugin.zonedSchedule(
        id++,
        title,
        body,
        when,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'replog_reminders',
            'RepLog reminders',
            channelDescription:
                'Optional local workout and membership reminders',
            visibility: NotificationVisibility.private,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    }

    for (final p in store.profiles.where((p) => !p.archived)) {
      final pref = p.reminders;
      for (var offset = 0; offset < 30; offset++) {
        final date = DateTime(
          now.year,
          now.month,
          now.day + offset,
          pref['hour'] as int,
          pref['minute'] as int,
        );
        if (!(pref['days'] as List).contains(date.weekday)) continue;
        final day = store.day(p.id, dateKey(date));
        if (pref['log'] == true &&
            !['completed', 'rest', 'skipped'].contains(day?.status)) {
          await schedule(
            date,
            'Training log',
            'Record your working sets or mark a rest day.',
            '/profile/${p.id}?tab=0',
          );
        }
        final tomorrow = store.day(
          p.id,
          dateKey(date.add(const Duration(days: 1))),
        );
        if (pref['plan'] == true && tomorrow == null) {
          await schedule(
            date,
            'Plan your training',
            'Prepare your next workout when convenient.',
            '/profile/${p.id}?tab=0',
          );
        }
      }
      if (pref['fee'] == true) {
        for (final m in store.memberships.where(
          (m) => m.profileId == p.id && !m.archived,
        )) {
          final due = DateTime.parse(m.due);
          for (final lead in {0, pref['before'] as int}) {
            final d = due.subtract(Duration(days: lead));
            await schedule(
              DateTime(d.year, d.month, d.day, 9),
              'Membership reminder',
              'A membership payment is approaching. Open RepLog for details.',
              '/profile/${p.id}?tab=4',
            );
          }
        }
      }
    }
  }
}
