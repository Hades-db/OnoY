import 'package:flutter/material.dart';

import '../../../core/app_version.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/section_title.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../backup/presentation/restore_backup_screen.dart';
import '../../backup/presentation/save_backup_screen.dart';
import '../../lock/presentation/lock_controller.dart';
import '../../lock/presentation/pin_flow_screen.dart';
import '../../reminders/presentation/reminder_controller.dart';
import '../../reminders/presentation/reminder_settings_card.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.lock,
    required this.theme,
    required this.reminders,
    required this.onRestored,
  });

  final LockController lock;
  final ThemeController theme;
  final ReminderController reminders;

  /// Данные заменены копией, экраны нужно построить заново.
  final VoidCallback onRestored;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _openPinFlow(BuildContext context, PinFlow flow) =>
      _open(context, PinFlowScreen(controller: lock, flow: flow));

  Future<void> _setTheme(BuildContext context, ThemeMode mode) async {
    try {
      await theme.select(mode);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить тему: $error')),
      );
    }
  }

  Future<void> _setBiometrics(BuildContext context, bool enabled) async {
    try {
      await lock.setBiometrics(enabled: enabled);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить настройку: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          const SectionTitle('Безопасность'),
          const SizedBox(height: 12),
          SurfaceCard(
            child: ListenableBuilder(
              listenable: lock,
              builder: (context, _) => Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.lock_outline),
                    title: const Text('Вход по PIN-коду'),
                    value: lock.hasPin,
                    onChanged: (enabled) => _openPinFlow(
                      context,
                      enabled ? PinFlow.create : PinFlow.remove,
                    ),
                  ),
                  if (lock.hasPin) ...[
                    ListTile(
                      leading: const Icon(Icons.password),
                      title: const Text('Изменить PIN-код'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openPinFlow(context, PinFlow.change),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint),
                      title: const Text('Вход по отпечатку или лицу'),
                      subtitle: lock.biometricsAvailable
                          ? null
                          : const Text(
                              'Сначала добавьте отпечаток или лицо '
                              'в настройках телефона',
                            ),
                      value: lock.canUseBiometrics,
                      onChanged: lock.biometricsAvailable
                          ? (enabled) => _setBiometrics(context, enabled)
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Напоминания'),
          const SizedBox(height: 12),
          ReminderSettingsCard(controller: reminders),
          const SizedBox(height: 20),
          const SectionTitle('Резервная копия'),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.save_outlined),
                  title: const Text('Сохранить копию'),
                  subtitle: const Text('Все данные в файле под паролем'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, const SaveBackupScreen()),
                ),
                ListTile(
                  leading: const Icon(Icons.settings_backup_restore),
                  title: const Text('Восстановить из копии'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(
                    context,
                    RestoreBackupScreen(onRestored: onRestored),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Оформление'),
          const SizedBox(height: 12),
          SurfaceCard(
            child: ValueListenableBuilder(
              valueListenable: theme,
              builder: (context, selected, _) => RadioGroup<ThemeMode>(
                groupValue: selected,
                onChanged: (mode) => _setTheme(context, mode!),
                child: const Column(
                  children: [
                    RadioListTile(
                      value: ThemeMode.system,
                      secondary: Icon(Icons.brightness_auto_outlined),
                      title: Text('Как в системе'),
                    ),
                    RadioListTile(
                      value: ThemeMode.light,
                      secondary: Icon(Icons.light_mode_outlined),
                      title: Text('Светлая'),
                    ),
                    RadioListTile(
                      value: ThemeMode.dark,
                      secondary: Icon(Icons.dark_mode_outlined),
                      title: Text('Тёмная'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('О приложении'),
          const SizedBox(height: 12),
          const InfoCard(
            icon: Icons.shield_outlined,
            title: 'Данные только у вас',
            message: 'Счета, показания и суммы хранятся только на этом '
                'телефоне. Перед его сменой сохраните резервную копию.',
          ),
          const SizedBox(height: 10),
          SurfaceCard(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Версия $appVersion'),
              subtitle: const Text('Лицензии использованных библиотек'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'OnoY',
                applicationVersion: appVersion,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
