import 'package:flutter/foundation.dart';

import '../../home_hub/data/billing_repository.dart';
import '../data/notification_gateway.dart';
import '../data/reminder_repository.dart';
import '../domain/reminder_plan.dart';

/// Настройки напоминаний и их расписание в системе.
class ReminderController extends ChangeNotifier {
  ReminderController({
    ReminderRepository? repository,
    BillingRepository? billing,
    NotificationGateway? notifications,
    DateTime Function() now = DateTime.now,
  })  : _repository = repository ?? ReminderRepository(),
        _billing = billing ?? BillingRepository(),
        _notifications = notifications ?? LocalNotificationGateway(),
        _now = now;

  final ReminderRepository _repository;
  final BillingRepository _billing;
  final NotificationGateway _notifications;
  final DateTime Function() _now;

  ReminderSettings settings = const ReminderSettings();

  /// false — напоминания включены здесь, но запрещены в настройках телефона.
  bool isAllowed = true;

  Future<void> _queue = Future.value();

  /// Пересоставляет расписание по текущим данным. Вызывается при открытии и
  /// сворачивании приложения, этого достаточно: данные меняются только в нём.
  Future<void> sync() {
    // По очереди, чтобы два пересчёта не перемешали расписание.
    return _queue = _queue.then((_) => _sync()).catchError((Object error) {
      debugPrint('Не удалось обновить напоминания: $error');
    });
  }

  Future<void> _sync() async {
    settings = await _repository.readSettings();
    isAllowed = !settings.isEnabled || await _notifications.isAllowed();
    notifyListeners();
    await _notifications.replaceAll(
      settings.isEnabled
          ? planReminders(
              now: _now(),
              settings: settings,
              bills: [
                ...await _billing.getBills(),
                ...await _billing.getUpcomingFixedBills(
                  _now(),
                  ReminderSettings.months,
                ),
              ],
              meters: await _repository.getMeters(),
            )
          : const [],
    );
  }

  /// Сохраняет настройки. false — уведомления запрещены в телефоне.
  Future<bool> update(ReminderSettings next) async {
    if (next.isEnabled && !await _notifications.isAllowed()) {
      if (!await _notifications.requestPermission()) {
        isAllowed = false;
        notifyListeners();
        return false;
      }
    }
    await _repository.writeSettings(next);
    await sync();
    return true;
  }
}
