import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../lock_controller.dart';

/// Точки PIN-кода и цифровая клавиатура. Когда введены все цифры, вызывает
/// [onCompleted] и очищается.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.onCompleted,
    this.message,
    this.isError = false,
    this.enabled = true,
    this.onBiometrics,
    this.footer,
  });

  final String title;
  final Future<void> Function(String pin) onCompleted;
  final String? message;
  final bool isError;
  final bool enabled;

  /// null — кнопки биометрии нет.
  final VoidCallback? onBiometrics;
  final Widget? footer;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  bool _isBusy = false;

  bool get _enabled => widget.enabled && !_isBusy;

  Future<void> _add(int digit) async {
    if (!_enabled) return;
    setState(() => _pin += '$digit');
    if (_pin.length < LockController.pinLength) return;
    setState(() => _isBusy = true);
    try {
      await widget.onCompleted(_pin);
    } finally {
      if (mounted) {
        setState(() {
          _pin = '';
          _isBusy = false;
        });
      }
    }
  }

  void _erase() {
    if (!_enabled || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            // Место под две строки занято всегда, чтобы клавиши не прыгали.
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  widget.message ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: widget.isError
                        ? context.colors.due
                        : context.colors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              label:
                  'Введено цифр: ${_pin.length} из ${LockController.pinLength}',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < LockController.pinLength; i++)
                    Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.symmetric(horizontal: 9),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _pin.length ? context.colors.primary : null,
                        border: Border.all(
                            color: context.colors.primary, width: 1.5),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            for (final row in const [
              [1, 2, 3],
              [4, 5, 6],
              [7, 8, 9],
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (final digit in row) _digitKey(digit)],
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _cell(
                  widget.onBiometrics == null
                      ? null
                      : IconButton(
                          onPressed: widget.onBiometrics,
                          tooltip: 'Войти по отпечатку или лицу',
                          iconSize: 30,
                          color: context.colors.primary,
                          icon: const Icon(Icons.fingerprint),
                        ),
                ),
                _digitKey(0),
                _cell(
                  IconButton(
                    onPressed: _enabled ? _erase : null,
                    tooltip: 'Стереть цифру',
                    iconSize: 26,
                    icon: const Icon(Icons.backspace_outlined),
                  ),
                ),
              ],
            ),
            if (widget.footer case final footer?) ...[
              const SizedBox(height: 12),
              footer,
            ],
          ],
        ),
      ),
    );
  }

  Widget _cell(Widget? child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: SizedBox.square(dimension: 68, child: child),
      );

  Widget _digitKey(int digit) => _cell(
        TextButton(
          onPressed: _enabled ? () => _add(digit) : null,
          style: TextButton.styleFrom(
            shape: const CircleBorder(),
            backgroundColor: context.colors.softPrimary,
            foregroundColor: context.colors.textPrimary,
            textStyle:
                const TextStyle(fontSize: 26, fontWeight: FontWeight.w500),
          ),
          child: Text('$digit'),
        ),
      );
}
