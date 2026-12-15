import 'package:flutter/material.dart';

import 'lock_controller.dart';
import 'lock_screen.dart';
import 'widgets/pin_pad.dart';

enum PinFlow {
  /// Первый запуск: PIN-код можно отложить.
  welcome,
  create,
  change,
  remove,
}

enum _Step { current, enterNew, repeat }

/// Создание, смена и отключение PIN-кода.
class PinFlowScreen extends StatefulWidget {
  const PinFlowScreen(
      {super.key, required this.controller, required this.flow});

  final LockController controller;
  final PinFlow flow;

  @override
  State<PinFlowScreen> createState() => _PinFlowScreenState();
}

class _PinFlowScreenState extends State<PinFlowScreen> {
  late _Step _step = switch (widget.flow) {
    PinFlow.change || PinFlow.remove => _Step.current,
    PinFlow.welcome || PinFlow.create => _Step.enterNew,
  };
  String? _newPin;
  String? _error;

  LockController get _controller => widget.controller;

  Future<void> _submit(String pin) async {
    try {
      switch (_step) {
        case _Step.current:
          await _checkCurrent(pin);
        case _Step.enterNew:
          _goTo(_Step.repeat, newPin: pin);
        case _Step.repeat:
          if (pin != _newPin) {
            _goTo(_Step.enterNew, error: 'PIN-коды не совпали. Начните заново');
            return;
          }
          await _controller.setPin(pin);
          // На первом запуске экран сменит само приложение.
          if (mounted && widget.flow != PinFlow.welcome) {
            Navigator.of(context).pop();
          }
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Не удалось сохранить: $error');
    }
  }

  Future<void> _checkCurrent(String pin) async {
    final result = await _controller.checkPin(pin);
    if (!mounted) return;
    if (result != PinCheck.correct) {
      setState(() => _error = pinErrorText(_controller, wasWrong: true));
      return;
    }
    if (widget.flow == PinFlow.remove) {
      await _controller.removePin();
      if (mounted) Navigator.of(context).pop();
    } else {
      _goTo(_Step.enterNew);
    }
  }

  void _goTo(_Step step, {String? newPin, String? error}) => setState(() {
        _step = step;
        _newPin = newPin;
        _error = error;
      });

  Future<void> _skip() async {
    try {
      await _controller.skipSetup();
    } catch (error) {
      if (mounted) setState(() => _error = 'Не удалось сохранить: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWelcome = widget.flow == PinFlow.welcome;
    final hint = switch (_step) {
      _Step.current => null,
      _Step.enterNew when isWelcome =>
        'Он защитит ваши счета, если телефон попадёт в чужие руки.',
      _Step.enterNew ||
      _Step.repeat =>
        'Запомните его: восстановить PIN-код нельзя.',
    };
    return Scaffold(
      appBar: isWelcome
          ? null
          : AppBar(
              title: Text(
                widget.flow == PinFlow.remove
                    ? 'Отключение PIN-кода'
                    : 'PIN-код',
              ),
            ),
      body: SafeArea(
        child: PinPad(
          title: switch (_step) {
            _Step.current => 'Введите текущий PIN-код',
            _Step.enterNew => 'Придумайте PIN-код',
            _Step.repeat => 'Повторите PIN-код',
          },
          message: _error ?? hint,
          isError: _error != null,
          onCompleted: _submit,
          footer: isWelcome
              ? TextButton(onPressed: _skip, child: const Text('Не сейчас'))
              : null,
        ),
      ),
    );
  }
}
