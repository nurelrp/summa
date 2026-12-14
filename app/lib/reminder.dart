// The evening reminder (Android): a notification at the chosen time on the next days, skipped today once a level
// or the daily puzzle is solved. Planned again on start and whenever the app goes to the background.
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'save.dart';
import 'strings.dart';

final _n = FlutterLocalNotificationsPlugin();
bool _ready = false;
const _ids = [100, 101, 102, 103, 104, 105, 106];

bool get remindSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<void> _init() async {
  if (_ready) return;
  tzdata.initializeTimeZones();
  try {
    tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
  } catch (_) {
    tz.setLocalLocation(tz.getLocation('Asia/Bishkek'));
  }
  await _n.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  _ready = true;
}

/// Asks Android for permission to show notifications. Returns false when the player said no.
Future<bool> askReminderPermission() async {
  if (!remindSupported) return false;
  await _init();
  return await _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? false;
}

/// Plans the reminders for the coming week again.
Future<void> planReminders() async {
  if (!remindSupported) return;
  try {
    await _init();
    for (final id in _ids) {
      await _n.cancel(id: id);
    }
    if (!save.remind) return;
    final now = tz.TZDateTime.now(tz.local);
    final details = NotificationDetails(
        android: AndroidNotificationDetails('reminders', tr('Напоминания', 'Reminders', 'Эскертүүлөр'), channelDescription: tr('Вечернее напоминание сыграть', 'An evening reminder to play', 'Оюн ойноо жөнүндө кечки эскертүү')));
    final played = save.streakLast == today(), streak = save.liveStreak;
    for (var i = 0; i < _ids.length; i++) {
      final d = now.add(Duration(days: i));
      final at = tz.TZDateTime(tz.local, d.year, d.month, d.day, save.remindAt ~/ 60, save.remindAt % 60);
      if (!at.isAfter(now)) continue;
      if (i == 0 && played) continue; // already played today
      // the streak is still alive today, and tomorrow if today counts
      final keep = streak > 0 && (i == 0 || (i == 1 && played));
      await _n.zonedSchedule(
        id: _ids[i],
        scheduledDate: at,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: tr('Numo: время для пары цепочек', 'Numo: time for a few chains', 'Numo: бир нече чынжырга убакыт'),
        body: keep
            ? tr('Серия $streak ${daysRu(streak)} — не прерывайте её. Хватит одного уровня или задачи дня.', 'A $streak-day streak — keep it going. One level or the daily puzzle is enough.', '$streak күндүк катар — үзбөңүз. Бир деңгээл же күндүн тапшырмасы жетиштүү.')
            : tr('Новая задача дня уже ждёт.', 'A new daily puzzle is waiting.', 'Күндүн жаңы тапшырмасы күтүп турат.'),
      );
    }
  } catch (_) {
    // reminders are a nice extra: a failure here must never stop the app
  }
}

String daysRu(int n) {
  final a = n % 10, b = n % 100;
  if (a == 1 && b != 11) return 'день';
  if (a >= 2 && a <= 4 && (b < 12 || b > 14)) return 'дня';
  return 'дней';
}

String timeText(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
