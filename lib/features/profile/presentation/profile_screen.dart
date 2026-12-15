import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../lock/presentation/lock_controller.dart';
import '../../lock/presentation/pin_flow_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.lock});

  final LockController lock;

  void _openPinFlow(BuildContext context, PinFlow flow) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PinFlowScreen(controller: lock, flow: flow),
      ),
    );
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
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        children: [
          Text(
            'Профиль',
            style: textTheme.headlineMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Безопасность',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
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
          const InfoCard(
            icon: Icons.person_outline,
            title: 'Скоро здесь появится больше',
            message: 'Личные данные, уведомления о новых счетах и поддержка.',
          ),
        ],
      ),
    );
  }
}
