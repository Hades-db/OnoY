import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/meter_reading.dart';

typedef ReadingDraft = ({double value, DateTime takenAt});

/// Возвращает введённое показание счётчика и его дату.
class ReadingDialog extends StatefulWidget {
  const ReadingDialog(
      {super.key, required this.unit, this.readings = const []});

  final String unit;

  /// Прежние показания, последние первыми.
  final List<MeterReading> readings;

  @override
  State<ReadingDialog> createState() => _ReadingDialogState();
}

class _ReadingDialogState extends State<ReadingDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  DateTime _day = DateUtils.dateOnly(DateTime.now());

  /// Показание, о котором человек уже предупреждён: после замены счётчика оно
  /// допустимо, поэтому повторное нажатие его сохраняет.
  double? _confirmed;

  MeterReading? get _previous => widget.readings
      .where((r) => !DateUtils.dateOnly(r.takenAt).isAfter(_day))
      .firstOrNull;

  MeterReading? get _next => widget.readings
      .where((r) => DateUtils.dateOnly(r.takenAt).isAfter(_day))
      .lastOrNull;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _validate(String? input) {
    final value = parseReading(input ?? '');
    if (value == null) return 'Введите показание, например 1520';
    if (value == _confirmed) return null;
    final (previous, next) = (_previous, _next);
    final problem = previous != null && value < previous.value
        ? 'Меньше предыдущего'
        : next != null && value > next.value
            ? 'Больше следующего: ${formatReading(next.value)}'
            : null;
    if (problem == null) return null;
    _confirmed = value;
    return '$problem. Если счётчик заменён, нажмите «Сохранить» ещё раз';
  }

  Future<void> _pickDay() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Дата показания',
    );
    if (day == null || !mounted) return;
    setState(() {
      _day = day;
      _confirmed = null;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    Navigator.of(context).pop<ReadingDraft>((
      value: parseReading(_controller.text)!,
      // У прошедших дней время неизвестно: конец дня ставит показание после
      // уже внесённых в тот же день.
      takenAt: DateUtils.isSameDay(_day, now)
          ? now
          : DateTime(_day.year, _day.month, _day.day, 23, 59),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final previous = _previous;
    return AlertDialog(
      scrollable: true,
      title: const Text('Показания счётчика'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _controller,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Показание',
                suffixText: widget.unit,
                helperText: previous == null
                    ? null
                    : 'Предыдущее: ${formatReading(previous.value)}',
                errorMaxLines: 3,
              ),
              validator: _validate,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDay,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Дата',
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(formatDate(_day)),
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
