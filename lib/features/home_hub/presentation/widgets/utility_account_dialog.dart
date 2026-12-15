import 'package:flutter/material.dart';

import '../../../../shared/models/utility_account.dart';

class UtilityAccountDraft {
  const UtilityAccountDraft({
    required this.provider,
    required this.accountNumber,
  });

  final String provider;
  final String accountNumber;
}

class UtilityAccountDialog extends StatefulWidget {
  const UtilityAccountDialog({super.key, required this.type, this.account});

  final UtilityType type;

  /// Уже привязанный счёт: если передан, форма открывается для изменения.
  final UtilityAccount? account;

  @override
  State<UtilityAccountDialog> createState() => _UtilityAccountDialogState();
}

class _UtilityAccountDialogState extends State<UtilityAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _providerController = TextEditingController(
    text: widget.account?.provider,
  );
  late final _accountNumberController = TextEditingController(
    text: widget.account?.accountNumber,
  );

  @override
  void dispose() {
    _providerController.dispose();
    _accountNumberController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      UtilityAccountDraft(
        provider: _providerController.text.trim(),
        accountNumber: _accountNumberController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(
        '${widget.account == null ? 'Подключить' : 'Изменить'}: ${widget.type.label}',
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Реквизиты сохранятся на устройстве. Суммы начислений пока вводятся вручную.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _providerController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Поставщик'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Укажите поставщика';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _accountNumberController,
              decoration: const InputDecoration(labelText: 'Лицевой счёт'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Введите номер лицевого счёта';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Сохранить')),
      ],
    );
  }
}
