import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/savings_reminder_plan.dart';
import '../utils/money.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  Future<bool> refreshTimeZone() async {
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      final location = tz.getLocation(zone.identifier);
      final changed = tz.local.name != location.name;
      tz.setLocalLocation(location);
      if (changed && await dailyEnabled()) await scheduleDailyTenPMReminder();
      return changed;
    } catch (_) {
      return false;
    }
  }

  Future<bool> dailyEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(
        'daily_reminder_enabled',
      ) ??
      false;

  Future<bool> setDailyEnabled(bool enabled) async {
    if (enabled && !(await Permission.notification.request()).isGranted) {
      return false;
    }
    if (enabled) {
      await scheduleDailyTenPMReminder();
    } else {
      await cancelNotification(100);
    }
    await (await SharedPreferences.getInstance()).setBool(
      'daily_reminder_enabled',
      enabled,
    );
    return true;
  }

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
          requestSoundPermission: false,
          requestBadgePermission: false,
          requestAlertPermission: false,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await _flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
    );
  }

  Future<void> showLimitExceededNotification(
    double limit,
    double currentTotal,
  ) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'expense_alerts',
          'Expense Alerts',
          channelDescription: 'Notifications for monthly limits',
          importance: Importance.max,
          priority: Priority.high,
        );
    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await _flutterLocalNotificationsPlugin.show(
      id: 0,
      title: 'Monthly Limit Exceeded!',
      body:
          'You have exceeded your monthly limit of ${Money.format(limit)}. Current total: ${Money.format(currentTotal)}',
      notificationDetails: platformChannelSpecifics,
    );
  }

  Future<void> scheduleBillReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required bool Function() active,
    bool requestPermission = true,
  }) async {
    if (!active()) return;
    final permission = requestPermission
        ? await Permission.notification.request()
        : await Permission.notification.status;
    if (!permission.isGranted || !active()) return;
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'bill_reminders',
          'Bill Reminders',
          channelDescription: 'Notifications for upcoming bills',
          importance: Importance.max,
          priority: Priority.high,
        );
    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    // Don't schedule if the date is in the past
    if (scheduledDate.isBefore(DateTime.now())) {
      return;
    }

    final tz.TZDateTime tzScheduledDate = tz.TZDateTime(
      tz.local,
      scheduledDate.year,
      scheduledDate.month,
      scheduledDate.day,
      scheduledDate.hour,
      scheduledDate.minute,
    );

    try {
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzScheduledDate,
        notificationDetails: platformChannelSpecifics,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      // Logout can finish cancelling notifications while the plugin is busy.
      if (!active()) await cancelNotification(id);
    } catch (e) {
      // Notifications can be disabled in device settings.
    }
  }

  Future<void> scheduleDailyTenPMReminder() async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'daily_reminders',
          'Daily Reminders',
          channelDescription: 'Daily 10 PM reminder to log expenses',
          importance: Importance.max,
          priority: Priority.high,
        );
    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await _flutterLocalNotificationsPlugin.zonedSchedule(
      id: 100, // Fixed ID for daily reminder
      title: 'How much did you spend today? 💸',
      body: 'Take 10 seconds to add your daily expenses before the day ends!',
      scheduledDate: nextDailyReminder(tz.TZDateTime.now(tz.local)),
      notificationDetails: platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents:
          DateTimeComponents.time, // Matches the time every day
    );
  }

  static tz.TZDateTime nextDailyReminder(tz.TZDateTime now) {
    tz.TZDateTime scheduledDate = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      22,
    );
    if (!scheduledDate.isAfter(now)) {
      scheduledDate = tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + 1,
        22,
      );
    }
    return scheduledDate;
  }

  Future<void> cancelAll() => _flutterLocalNotificationsPlugin.cancelAll();

  Future<bool> requestSavingsPermission() async =>
      (await Permission.notification.request()).isGranted;

  Future<void> syncSavingsReminders(
    List<SavingsReminderPlan> plan,
    bool Function() active,
  ) async {
    final pending = await _flutterLocalNotificationsPlugin
        .pendingNotificationRequests();
    for (final item in pending.where(
      (item) => item.payload?.startsWith('savings:') == true,
    )) {
      if (!active()) return;
      await cancelNotification(item.id);
    }
    if (!active() || !(await Permission.notification.status).isGranted) return;
    // Leave capacity for daily/bill reminders on platforms with a pending limit.
    final otherCount = pending
        .where((item) => item.payload?.startsWith('savings:') != true)
        .length;
    final capacity = (60 - otherCount).clamp(0, 40);
    final used = pending
        .where((item) => item.payload?.startsWith('savings:') != true)
        .map((item) => item.id)
        .toSet();
    var id = 1800000000;
    for (final reminder in plan.take(capacity)) {
      if (!active()) return;
      while (used.contains(id)) {
        id++;
      }
      final scheduledId = id++;
      await _flutterLocalNotificationsPlugin.zonedSchedule(
        id: scheduledId,
        title: 'A little progress for ${reminder.goal.name}',
        body:
            'No deposit recorded this month. Add to your savings goal when you are ready.',
        scheduledDate: reminder.date,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'savings_reminders',
            'Savings Reminders',
            channelDescription: 'Monthly reminders for savings goals',
            importance: Importance.defaultImportance,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'savings:${reminder.goal.id}',
      );
      if (!active()) {
        await cancelNotification(scheduledId);
        return;
      }
    }
  }

  Future<void> cancelNotification(int id) async {
    await _flutterLocalNotificationsPlugin.cancel(id: id);
  }
}
