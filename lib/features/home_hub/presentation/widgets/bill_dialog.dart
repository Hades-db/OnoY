import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/currency.dart';

class BillDraft {
  const BillDraft({required this.amount, required this.period});

  final int amount;
  final DateTime period;
}

class BillDialog extends StatefulWidget {
  const BillDialog({super.key, this.initialAmount});

  /// Сумма в тыйынах, если она уже известна, например из QR-кода.
  final int? initialAmount;

  @override
  State<BillDialog> createState() => _BillDialogState();
}

class _BillDialogState extends State<BillDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _amountController = TextEditingController(
    text: switch (widget.initialAmount) {
      final amount? => formatAmountValue(amount, Currency.kgs),
      null => '',
    },
  );

  late final List<DateTime> _periods;
  late DateTime _period;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _periods = [for (var i = 0; i < 12; i++) DateTime(now.year, now.month - i)];
    _period = _periods.first;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      BillDraft(amount: parseMoney(_amountController.text)!, period: _period),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Новое начисление'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Сумма',
                suffixText: 'сом',
              ),
              validator: (value) => parseMoney(value ?? '') == null
                  ? 'Введите сумму, например 1250,50'
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DateTime>(
              initialValue: _period,
              decoration: const InputDecoration(labelText: 'За месяц'),
              items: [
                for (final period in _periods)
                  DropdownMenuItem(
                    value: period,
                    child: Text(formatPeriod(period)),
                  ),
              ],
              onChanged: (period) => _period = period ?? _period,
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
