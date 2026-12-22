import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Копирует лицевой счёт, чтобы вставить его в приложение банка.
class AccountNumberButton extends StatelessWidget {
  const AccountNumberButton(this.number, {super.key});

  final String number;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var message = 'Лицевой счёт скопирован: $number';
    try {
      await Clipboard.setData(ClipboardData(text: number));
    } catch (error) {
      message = 'Не удалось скопировать: $error';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => _copy(context),
      icon: const Icon(Icons.copy_outlined, size: 18),
      label: Text(number),
    );
  }
}
