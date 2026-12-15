import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/formatters.dart';
import '../../../shared/models/currency.dart';
import '../../../shared/models/money_account.dart';
import '../domain/card_number.dart';

/// Форма нового счёта или изменения [account]. Сохраняет через [onSave]
/// и закрывается, только если сохранение удалось.
class MoneyAccountFormScreen extends StatefulWidget {
  const MoneyAccountFormScreen({
    super.key,
    required this.kind,
    required this.onSave,
    this.account,
    this.number = '',
  });

  final MoneyAccountKind kind;
  final Future<void> Function(MoneyAccountDraft draft) onSave;
  final MoneyAccount? account;

  /// Полный номер изменяемого счёта.
  final String number;

  @override
  State<MoneyAccountFormScreen> createState() => _MoneyAccountFormScreenState();
}

class _MoneyAccountFormScreenState extends State<MoneyAccountFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _number;
  late final TextEditingController _balance;

  late Currency _currency;
  late CardNetwork _network;
  late bool _isCredit;
  bool _isSaving = false;

  bool get _isCard => widget.kind == MoneyAccountKind.card;

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _currency = account?.currency ??
        (widget.kind == MoneyAccountKind.crypto ? Currency.usdt : Currency.kgs);
    _network = account?.network ?? CardNetwork.elcart;
    _isCredit = account?.isCredit ?? false;
    _name = TextEditingController(text: account?.name);
    _number = TextEditingController(
      text: _isCard ? groupCardNumber(widget.number) : widget.number,
    );
    _balance = TextEditingController(
      text: account == null
          ? ''
          : formatAmountValue(account.balance.abs(), account.currency),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _balance.dispose();
    super.dispose();
  }

  String get _plainNumber => _number.text.replaceAll(RegExp(r'\s'), '');

  void _onNumberChanged(String _) {
    if (!_isCard) return;
    final detected = detectNetwork(_plainNumber);
    if (detected != null && detected != _network) {
      setState(() => _network = detected);
    }
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final amount = parseAmount(_balance.text, _currency)!;
    setState(() => _isSaving = true);
    try {
      await widget.onSave(
        MoneyAccountDraft(
          kind: widget.kind,
          name: _name.text.trim(),
          currency: _currency,
          balance: _isCard && _isCredit ? -amount : amount,
          number: _plainNumber,
          network: _isCard ? _network : null,
          isCredit: _isCard && _isCredit,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить счёт: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final isCrypto = widget.kind == MoneyAccountKind.crypto;
    final (nameHint, numberLabel) = switch (widget.kind) {
      MoneyAccountKind.card => ('Например, Зарплатная', 'Номер карты'),
      MoneyAccountKind.wallet => ('Например, Элсом', 'Номер кошелька'),
      MoneyAccountKind.savings => ('Например, Вклад', 'Номер счёта'),
      MoneyAccountKind.crypto => ('Например, Основной', 'Адрес кошелька'),
    };

    return Scaffold(
      appBar: AppBar(title: Text(widget.kind.label)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: 'Название',
                    hintText: nameHint,
                    counterText: '',
                  ),
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Введите название' : null,
                ),
                gap,
                TextFormField(
                  controller: _number,
                  // Номер не должен попадать в словарь клавиатуры.
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: _isCard
                      ? TextInputType.number
                      : TextInputType.visiblePassword,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    if (_isCard)
                      FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
                  ],
                  onChanged: _onNumberChanged,
                  decoration: InputDecoration(
                    labelText: '$numberLabel (необязательно)',
                    helperText: _isCard
                        ? 'Хранится зашифрованным на этом устройстве. '
                            'CVV и срок действия не нужны.'
                        : 'Хранится зашифрованным на этом устройстве.',
                    helperMaxLines: 2,
                  ),
                  validator: (_) =>
                      _isCard ? validateCardNumber(_plainNumber) : null,
                ),
                gap,
                if (_isCard) ...[
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Дебетовая')),
                      ButtonSegment(value: true, label: Text('Кредитная')),
                    ],
                    selected: {_isCredit},
                    onSelectionChanged: (value) =>
                        setState(() => _isCredit = value.single),
                  ),
                  gap,
                  DropdownButtonFormField<CardNetwork>(
                    // Ключ пересоздаёт поле, когда систему определил номер.
                    key: ValueKey(_network),
                    initialValue: _network,
                    decoration: const InputDecoration(
                      labelText: 'Платёжная система',
                    ),
                    items: [
                      for (final network in CardNetwork.values)
                        DropdownMenuItem(
                          value: network,
                          child: Text(network.label),
                        ),
                    ],
                    onChanged: (value) => setState(() => _network = value!),
                  ),
                  gap,
                ],
                DropdownButtonFormField<Currency>(
                  initialValue: _currency,
                  decoration: const InputDecoration(labelText: 'Валюта'),
                  items: [
                    for (final currency in Currency.values)
                      if (currency.isCrypto == isCrypto)
                        DropdownMenuItem(
                          value: currency,
                          child: Text(currency.label),
                        ),
                  ],
                  onChanged: (value) => setState(() => _currency = value!),
                ),
                gap,
                TextFormField(
                  controller: _balance,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _isCard && _isCredit
                        ? 'Текущий долг'
                        : 'Текущий баланс',
                    helperText: _isCard && _isCredit
                        ? 'Вычитается из общего баланса. Нет долга — введите 0.'
                        : null,
                    suffixText: _currency.label,
                  ),
                  validator: (value) =>
                      parseAmount(value ?? '', _currency) == null
                          ? 'Введите сумму, например 1250,50'
                          : null,
                  onFieldSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _isSaving ? null : _save,
                  child: const Text('Сохранить'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
