import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/currency.dart';
import '../../../shared/models/tariff.dart';
import '../../../shared/models/utility_account.dart';
import '../../../shared/widgets/surface_card.dart';

/// Подключение услуги или налога и изменение уже подключённых.
/// Закрывается с [UtilityAccountDraft].
class UtilityAccountFormScreen extends StatefulWidget {
  const UtilityAccountFormScreen({super.key, required this.type, this.account});

  final UtilityType type;

  /// Уже привязанный счёт: если передан, форма открывается для изменения.
  final UtilityAccount? account;

  @override
  State<UtilityAccountFormScreen> createState() =>
      _UtilityAccountFormScreenState();
}

class _UtilityAccountFormScreenState extends State<UtilityAccountFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final _title = TextEditingController(text: widget.account?.title);
  late final _provider = TextEditingController(
    text: widget.account?.provider ??
        (widget.type.isTax ? 'Налоговая служба' : null),
  );
  late final _number = TextEditingController(
    text: widget.account?.accountNumber,
  );
  late final _fixed = TextEditingController(
    text: switch (widget.account?.fixedAmount) {
      final amount? => formatAmountValue(amount, Currency.kgs),
      null => null,
    },
  );
  final _price = TextEditingController();
  final _limit = TextEditingController();
  final _overPrice = TextEditingController();
  late bool _hasMeter = widget.account?.hasMeter ?? true;

  UtilityType get _type => widget.type;

  bool get _isNameRequired => _type == UtilityType.other;

  @override
  void initState() {
    super.initState();
    if (widget.account?.tariff case final tariff?) _fillTariff(tariff);
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _provider,
      _number,
      _fixed,
      _price,
      _limit,
      _overPrice,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fillTariff(Tariff tariff) {
    _price.text = formatPrice(tariff.price);
    _limit.text = switch (tariff.limit) {
      final limit? => formatReading(limit),
      null => '',
    };
    _overPrice.text = switch (tariff.overPrice) {
      final price? => formatPrice(price),
      null => '',
    };
  }

  Tariff? _readTariff() {
    if (!_hasMeter || _type.meterUnit == null) return null;
    final price = parsePrice(_price.text);
    if (price == null) return null;
    return Tariff(
      price: price,
      limit: parseReading(_limit.text),
      overPrice: parsePrice(_overPrice.text),
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      UtilityAccountDraft(
        type: _type,
        title: _title.text.trim(),
        provider: _provider.text.trim(),
        accountNumber: _number.text.trim(),
        hasMeter: _hasMeter,
        tariff: _readTariff(),
        fixedAmount: parseMoney(_fixed.text),
      ),
    );
  }

  static bool _isBlank(String? text) => text == null || text.trim().isEmpty;

  @override
  Widget build(BuildContext context) {
    final unit = _type.meterUnit;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.account == null ? 'Подключить' : 'Изменить'}: '
          '${_type.label}',
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._details(),
                if (unit != null) ...[
                  const SizedBox(height: 16),
                  SurfaceCard(
                    child: SwitchListTile(
                      secondary: const Icon(Icons.speed_outlined),
                      title: const Text('Есть счётчик'),
                      subtitle: const Text('Показания, расход и расчёт суммы'),
                      value: _hasMeter,
                      onChanged: (value) => setState(() => _hasMeter = value),
                    ),
                  ),
                  if (_hasMeter) ..._tariff(unit),
                ],
                if (!_type.isYearly) ..._fixedAmount(),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                  child: const Text('Сохранить'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _details() {
    final suggestions = _suggestedProviders(_type);
    return [
      TextFormField(
        controller: _provider,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: _type.isTax ? 'Кому платить' : 'Поставщик',
        ),
        validator: (value) =>
            !_type.isTax && _isBlank(value) ? 'Укажите поставщика' : null,
      ),
      if (suggestions.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final name in suggestions)
              ActionChip(
                label: Text(name),
                onPressed: () => _provider.text = name,
              ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      TextFormField(
        controller: _number,
        decoration: InputDecoration(
          labelText:
              _type.isTax ? 'Номер для оплаты (необязательно)' : 'Лицевой счёт',
        ),
        validator: (value) => !_type.isTax && _isBlank(value)
            ? 'Введите номер лицевого счёта'
            : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _title,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText:
              _isNameRequired ? 'Название' : 'Своё название (необязательно)',
          hintText: _isNameRequired ? 'Например, Охрана' : _type.label,
        ),
        validator: (value) =>
            _isNameRequired && _isBlank(value) ? 'Введите название' : null,
      ),
    ];
  }

  List<Widget> _tariff(String unit) {
    return [
      const SizedBox(height: 16),
      const _Heading(
        'Тариф',
        'Если указать, сумма посчитается сама после ввода показаний.',
      ),
      TextFormField(
        controller: _price,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Цена за $unit (необязательно)',
          suffixText: 'сом',
        ),
        validator: (value) {
          if (_isBlank(value)) {
            return _isBlank(_limit.text) && _isBlank(_overPrice.text)
                ? null
                : 'Введите основную цену';
          }
          return parsePrice(value!) == null ? 'Например, 1,64' : null;
        },
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _limit,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Лимит в месяц (необязательно)',
          suffixText: unit,
        ),
        validator: (value) {
          if (_isBlank(value)) {
            return _isBlank(_overPrice.text) ? null : 'Введите лимит';
          }
          return parseReading(value!) == null ? 'Например, 700' : null;
        },
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _overPrice,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Цена сверх лимита (необязательно)',
          suffixText: 'сом',
        ),
        validator: (value) {
          if (_isBlank(value)) {
            return _isBlank(_limit.text) ? null : 'Введите цену сверх лимита';
          }
          return parsePrice(value!) == null ? 'Например, 2,94' : null;
        },
      ),
      if (_type == UtilityType.electricity) ...[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _fillTariff(Tariff.electricity2026),
            icon: const Icon(Icons.auto_fix_high_outlined),
            label: const Text('Для населения с 1 мая 2026'),
          ),
        ),
      ],
    ];
  }

  List<Widget> _fixedAmount() {
    return [
      const SizedBox(height: 16),
      const _Heading(
        'Одна и та же сумма каждый месяц',
        'Если указать, начисление будет появляться само.',
      ),
      TextFormField(
        controller: _fixed,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Сумма в месяц (необязательно)',
          suffixText: 'сом',
        ),
        validator: (value) => _isBlank(value) || parseMoney(value!) != null
            ? null
            : 'Введите сумму, например 350',
      ),
    ];
  }
}

/// Частые поставщики. Название можно вписать и своё.
List<String> _suggestedProviders(UtilityType type) => switch (type) {
      UtilityType.gas => const ['Газпром Кыргызстан'],
      UtilityType.coldWater => const ['Бишкекводоканал'],
      UtilityType.hotWater || UtilityType.heating => const ['Бишкектеплосеть'],
      UtilityType.waste => const ['Тазалык'],
      UtilityType.maintenance => const ['Бишкекгорлифт'],
      _ => const [],
    };

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.hint);

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(hint, style: TextStyle(color: context.colors.textSecondary)),
        ],
      ),
    );
  }
}
