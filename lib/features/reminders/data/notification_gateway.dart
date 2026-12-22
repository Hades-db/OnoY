import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminder_plan.dart';

/// Системные уведомления. Интерфейс нужен, чтобы подменять их в тестах.
abstract interface class NotificationGateway {
  /// Разрешены ли уведомления в настройках телефона.
  Future<bool> isAllowed();

  Future<bool> requestPermission();

  /// Отменяет всё запланированное и планирует [reminders].
  Future<void> replaceAll(List<PlannedReminder> reminders);
}

class LocalNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Напоминания',
      channelDescription: 'Неоплаченные счета и показания счётчиков',
      importance: Importance.high,
      priority: Priority.high,
      // Развёрнутое уведомление показывает список услуг целиком.
      styleInformation: BigTextStyleInformation(''),
      // На заблокированном экране Android скроет суммы, если так настроено.
      visibility: NotificationVisibility.private,
    ),
  );

  Future<void> _init() => _initialization ??= _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
      );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> isAllowed() async {
    await _init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) async {
    await _init();
    await _plugin.cancelAllPendingNotifications();
    // До Android 12 неточное напоминание могло опоздать на несколько суток,
    // зато точное не требует разрешения. На новых версиях разрешения у нас
    // нет, но там система задерживает неточное не больше чем на час.
    final canBeExact = await _android?.canScheduleExactNotifications() ?? false;
    for (final reminder in reminders) {
      await _plugin.zonedSchedule(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        // Момент времени уже точный, поэтому база часовых поясов не нужна.
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: canBeExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
