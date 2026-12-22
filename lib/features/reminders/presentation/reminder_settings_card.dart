import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/surface_card.dart';
import '../domain/reminder_plan.dart';
import 'reminder_controller.dart';

class ReminderSettingsCard extends StatelessWidget {
  const ReminderSettingsCard({super.key, required this.controller});

  final ReminderController controller;

  static Future<void> _openSettings() => const MethodChannel('kg.onoy/settings')
      .invokeMethod<void>('openAppSettings');

  Future<void> _update(BuildContext context, ReminderSettings next) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    var message = 'Разрешите OnoY уведомления в настройках телефона';
    SnackBarAction? action = SnackBarAction(
      label: 'Открыть',
      onPressed: _openSettings,
    );
    try {
      if (await controller.update(next)) return;
    } catch (error) {
      message = 'Не удалось сохранить настройку: $error';
      action = null;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
        persist: false,
      ),
    );
  }

  Future<void> _pickDay(BuildContext context) async {
    final settings = controller.settings;
    final day = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('День месяца'),
        content: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var day = 1; day <= ReminderSettings.maxDay; day++)
              SizedBox.square(
                dimension: 48,
                child: day == settings.day
                    ? FilledButton(
                        onPressed: () => Navigator.of(context).pop(day),
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$day'),
                      )
                    : TextButton(
                        onPressed: () => Navigator.of(context).pop(day),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$day'),
                      ),
              ),
          ],
        ),
      ),
    );
    if (day == null || !context.mounted) return;
    await _update(context, settings.copyWith(day: day));
  }

  Future<void> _pickTime(BuildContext context) async {
    final settings = controller.settings;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: settings.hour, minute: settings.minute),
      // По-русски время всегда в 24 часах, но при 12-часовом формате в
      // телефоне окно не принимало бы с клавиатуры часы больше 12.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !context.mounted) return;
    await _update(
      context,
      settings.copyWith(hour: time.hour, minute: time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final settings = controller.settings;
          String two(int value) => value.toString().padLeft(2, '0');
          return Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: const Text('Об оплате счетов'),
                subtitle: const Text(
                  'Раз в месяц, если есть неоплаченные, '
                  'и за 3 дня до срока',
                ),
                value: settings.bills,
                onChanged: (value) =>
                    _update(context, settings.copyWith(bills: value)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.speed_outlined),
                title: const Text('О показаниях счётчиков'),
                subtitle: const Text('Если за месяц ещё не внесены'),
                value: settings.readings,
                onChanged: (value) =>
                    _update(context, settings.copyWith(readings: value)),
              ),
              if (settings.isEnabled) ...[
                ListTile(
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('День месяца'),
                  trailing: Text(
                    '${settings.day}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  onTap: () => _pickDay(context),
                ),
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Время'),
                  trailing: Text(
                    '${two(settings.hour)}:${two(settings.minute)}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  onTap: () => _pickTime(context),
                ),
                if (!controller.isAllowed)
                  ListTile(
                    leading: Icon(
                      Icons.notifications_off_outlined,
                      color: context.colors.due,
                    ),
                    title: Text(
                      'Уведомления запрещены в настройках телефона',
                      style: TextStyle(color: context.colors.due),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openSettings,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
