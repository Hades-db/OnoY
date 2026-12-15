import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lock_controller.dart';
import 'widgets/pin_pad.dart';

/// «Неверный PIN-код» или сколько осталось ждать; null — ошибки нет.
String? pinErrorText(LockController controller, {required bool wasWrong}) {
  final blocked = controller.blockedFor;
  if (blocked > Duration.zero) {
    final seconds = (blocked.inMilliseconds / 1000).ceil();
    final text =
        seconds >= 60 ? '${(seconds / 60).ceil()} мин' : '$seconds сек';
    return 'Слишком много попыток. Подождите $text';
  }
  if (!wasWrong) return null;
  final left = controller.attemptsLeft;
  return left == 0
      ? 'Неверный PIN-код'
      : 'Неверный PIN-код. Осталось попыток до паузы: $left';
}

Future<void> confirmErase(
    BuildContext context, LockController controller) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Стереть все данные?'),
      content: const Text(
        'PIN-код нельзя восстановить. Можно начать заново, но объекты, '
        'начисления, история и счета удалятся безвозвратно.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Отмена'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Стереть всё'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await controller.eraseEverything();
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Не удалось стереть: $error')));
  }
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.controller});

  final LockController controller;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _wasWrong = false;

  /// Обновляет обратный отсчёт паузы.
  Timer? _timer;

  LockController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_controller.blockedFor > Duration.zero) {
        setState(() => _wasWrong = false);
      } else if (!_wasWrong) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.unlockWithBiometrics();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _submit(String pin) async {
    try {
      final result = await _controller.unlockWithPin(pin);
      if (!mounted || result == PinCheck.correct) return;
      HapticFeedback.heavyImpact();
      setState(() => _wasWrong = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось проверить PIN-код: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = pinErrorText(_controller, wasWrong: _wasWrong);
    return PopScope(
      canPop: false,
      // «Назад» сворачивает приложение, а не открывает экран под блокировкой.
      onPopInvokedWithResult: (didPop, _) {
        // didPop — экран закрылся сам после верного PIN-кода.
        if (!didPop) SystemNavigator.pop();
      },
      child: Scaffold(
        body: SafeArea(
          child: PinPad(
            title: 'Введите PIN-код',
            message: error,
            isError: error != null,
            enabled: _controller.blockedFor == Duration.zero,
            onCompleted: _submit,
            onBiometrics: _controller.canUseBiometrics
                ? _controller.unlockWithBiometrics
                : null,
            footer: TextButton(
              onPressed: () => confirmErase(context, _controller),
              child: const Text('Забыли PIN-код?'),
            ),
          ),
        ),
      ),
    );
  }
}
