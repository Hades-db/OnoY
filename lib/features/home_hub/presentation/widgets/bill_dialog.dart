import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/bill.dart';
import '../../../../shared/models/currency.dart';
import '../../../../shared/models/utility_account.dart';
import '../../domain/bill_summary.dart';

class BillDraft {
  const BillDraft({required this.amount, required this.period, this.dueDate});

  final int amount;
  final DateTime period;
  final DateTime? dueDate;
}

/// Новое начисление или, если передано [bill], изменение существующего.
class BillDialog extends StatefulWidget {
  const BillDialog({
    super.key,
    required this.type,
    this.bill,
    this.existing = const [],
    this.initialAmount,
    this.initialPeriod,
    this.hint,
  });

  final UtilityType type;
  final Bill? bill;

  /// Начисления этой же услуги: по ним видны повторы и обычный срок оплаты.
  final List<Bill> existing;

  /// Сумма в тыйынах, если она уже известна, например из QR-кода.
  final int? initialAmount;
  final DateTime? initialPeriod;

  /// Пояснение, откуда взялась сумма.
  final String? hint;

  @override
  State<BillDialog> createState() => _BillDialogState();
}

class _BillDialogState extends State<BillDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _amountController = TextEditingController(
    text: switch (widget.bill?.amount ?? widget.initialAmount) {
      final amount? => formatAmountValue(amount, Currency.kgs),
      null => '',
    },
  );

  late final List<DateTime> _periods;
  late DateTime _period;
  DateTime? _dueDate;

  /// Пока срок не трогали, он подстраивается под выбранный период.
  late bool _isDueDateChosen = widget.bill != null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final known = widget.bill?.period ?? widget.initialPeriod;
    _periods = {
      if (widget.type.isYearly)
        for (var i = 0; i < 6; i++) DateTime(now.year - i)
      else
        for (var i = 0; i < 12; i++) DateTime(now.year, now.month - i),
      if (known != null) known,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    _period = known ?? _periods.first;
    _dueDate = _isDueDateChosen ? widget.bill?.dueDate : _suggestDueDate();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  DateTime? _suggestDueDate() {
    final previous =
        widget.existing.where((bill) => bill.dueDate != null).firstOrNull;
    return suggestDueDate(
      widget.type,
      _period,
      previous: previous == null
          ? null
          : (period: previous.period, dueDate: previous.dueDate!),
    );
  }

  String _periodLabel(DateTime period) =>
      widget.type.isYearly ? '${period.year} год' : formatPeriod(period);

  void _selectPeriod(DateTime? period) {
    if (period == null) return;
    setState(() {
      _period = period;
      if (!_isDueDateChosen) _dueDate = _suggestDueDate();
    });
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: 'Оплатить до',
    );
    if (date == null || !mounted) return;
    setState(() {
      _dueDate = date;
      _isDueDateChosen = true;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      BillDraft(
        amount: parseMoney(_amountController.text)!,
        period: _period,
        dueDate: _dueDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dueDate = _dueDate;
    final hint = widget.hint;
    final isRepeated = widget.existing.any(
      (bill) => bill.id != widget.bill?.id && bill.period == _period,
    );
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.bill == null ? 'Новое начисление' : 'Изменить начисление',
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hint != null) ...[
              Text(hint, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 14),
            ],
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
              isExpanded: true,
              decoration: InputDecoration(
                labelText: widget.type.isYearly ? 'За год' : 'За месяц',
                helperText: isRepeated ? 'За этот период уже есть' : null,
              ),
              items: [
                for (final period in _periods)
                  DropdownMenuItem(
                    value: period,
                    child: Text(_periodLabel(period)),
                  ),
              ],
              onChanged: _selectPeriod,
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDueDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                isEmpty: dueDate == null,
                decoration: InputDecoration(
                  labelText: 'Оплатить до (необязательно)',
                  suffixIcon: dueDate == null
                      ? const Icon(Icons.calendar_today_outlined)
                      : IconButton(
                          tooltip: 'Убрать срок',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _dueDate = null;
                            _isDueDateChosen = true;
                          }),
                        ),
                ),
                child: dueDate == null ? null : Text(formatDate(dueDate)),
              ),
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
