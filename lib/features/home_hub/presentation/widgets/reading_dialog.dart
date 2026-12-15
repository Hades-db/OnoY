import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';

/// Возвращает введённое показание счётчика.
class ReadingDialog extends StatefulWidget {
  const ReadingDialog({super.key, required this.unit, this.previous});

  final String unit;
  final double? previous;

  @override
  State<ReadingDialog> createState() => _ReadingDialogState();
}

class _ReadingDialogState extends State<ReadingDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  /// Меньшее показание, о котором пользователь уже предупреждён: после замены
  /// счётчика оно допустимо, поэтому повторное нажатие его сохраняет.
  double? _confirmedLower;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _validate(String? input) {
    final value = parseReading(input ?? '');
    if (value == null) return 'Введите показание, например 1520';
    final previous = widget.previous;
    if (previous != null && value < previous && value != _confirmedLower) {
      _confirmedLower = value;
      return 'Меньше предыдущего. Если счётчик заменён, '
          'нажмите «Сохранить» ещё раз';
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(parseReading(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final previous = widget.previous;
    return AlertDialog(
      scrollable: true,
      title: const Text('Показания счётчика'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Текущее показание',
            suffixText: widget.unit,
            helperText: previous == null
                ? null
                : 'Предыдущее: ${formatReading(previous)}',
            errorMaxLines: 3,
          ),
          validator: _validate,
          onFieldSubmitted: (_) => _submit(),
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
