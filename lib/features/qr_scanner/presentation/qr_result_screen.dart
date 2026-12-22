import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/sensitive_clipboard.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/property.dart';
import '../../../shared/models/utility_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../home_hub/data/billing_repository.dart';
import '../../home_hub/presentation/widgets/bill_dialog.dart';
import '../../home_hub/presentation/widgets/utility_icon.dart';
import '../domain/payment_qr.dart';

/// Что записано в коде и к какой услуге добавить начисление.
/// Закрывается с true, если начисление сохранено.
class QrResultScreen extends StatefulWidget {
  const QrResultScreen({
    super.key,
    required this.qr,
    required this.accounts,
    this.billing,
  });

  final PaymentQr qr;
  final List<(Property, UtilityAccount)> accounts;
  final BillingRepository? billing;

  @override
  State<QrResultScreen> createState() => _QrResultScreenState();
}

class _QrResultScreenState extends State<QrResultScreen> {
  late final _billing = widget.billing ?? BillingRepository();

  /// Единственный вариант суммы выбран сразу, из двух выбирает человек.
  late int? _amount = _amounts.length == 1 ? _amounts.single : null;

  PaymentQr get _qr => widget.qr;

  List<int> get _amounts => _qr.amountCandidates;

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addBill(UtilityAccount account) async {
    var existing = const <Bill>[];
    try {
      existing = await _billing.getBills(accountId: account.id);
    } catch (_) {
      // Без прежних начислений не будет только подсказок. Если база
      // недоступна, об этом скажет сохранение.
    }
    if (!mounted) return;
    final draft = await showDialog<BillDraft>(
      context: context,
      builder: (_) => BillDialog(
        type: account.type,
        existing: existing,
        initialAmount: _amount,
      ),
    );
    if (draft == null) return;
    try {
      await _billing.addBill(
        accountId: account.id,
        amount: draft.amount,
        period: draft.period,
        dueDate: draft.dueDate,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      _showMessage('Не удалось сохранить начисление: $error');
    }
  }

  Future<void> _copy() async {
    try {
      await copySensitive(_qr.raw);
      _showMessage('Содержимое кода скопировано');
    } catch (error) {
      _showMessage('Не удалось скопировать: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Код распознан')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            if (_qr.isPayment)
              ..._payment()
            else
              const InfoCard(
                icon: Icons.help_outline,
                title: 'Это не похоже на платёжный код',
                message: 'Проверьте содержимое ниже. Сумму из квитанции можно '
                    'ввести вручную.',
              ),
            const SizedBox(height: 24),
            const _Title('Добавить начисление'),
            const SizedBox(height: 12),
            if (widget.accounts.isEmpty)
              const InfoCard(
                icon: Icons.link_off,
                title: 'Нет подключённых услуг',
                message: 'Подключите услугу на вкладке «Мой дом», чтобы '
                    'добавлять начисления.',
              ),
            for (final (property, account) in widget.accounts) ...[
              SurfaceCard(
                child: ListTile(
                  onTap: () => _addBill(account),
                  leading: UtilityIcon(type: account.type),
                  title: Text(account.name),
                  subtitle: Text(
                    [
                      property.name,
                      if (account.provider.isNotEmpty) account.provider,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.add),
                ),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 14),
            SurfaceCard(
              child: ExpansionTile(
                title: const Text('Содержимое кода'),
                shape: const Border(),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                children: [
                  Text(_qr.raw, style: const TextStyle(height: 1.4)),
                  const SizedBox(height: 8),
                  for (final field in _qr.fields) ...[
                    if (field.children.isEmpty)
                      Text('${field.id}: ${field.value}')
                    else
                      for (final child in field.children)
                        Text('${field.id}.${child.id}: ${child.value}'),
                  ],
                  TextButton.icon(
                    onPressed: _copy,
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Скопировать'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _payment() {
    final merchant = _qr.merchant;
    return [
      if (merchant != null) ...[
        Text(
          'Получатель',
          style: TextStyle(color: context.colors.textSecondary),
        ),
        const SizedBox(height: 4),
        _Title(merchant),
        const SizedBox(height: 16),
      ],
      Text('Сумма', style: TextStyle(color: context.colors.textSecondary)),
      const SizedBox(height: 4),
      if (_amounts.isEmpty)
        Text(
          _qr.amountText == null
              ? 'В коде не указана — введите её из квитанции'
              : 'Не удалось разобрать: ${_qr.amountText}',
        )
      else if (_amounts.length == 1)
        Text(
          formatMoney(_amounts.single),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: context.colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
        )
      else ...[
        Text(
          'В коде записано «${_qr.amountText}». Выберите сумму, которая '
          'совпадает с квитанцией:',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final amount in _amounts)
              ChoiceChip(
                label: Text(formatMoney(amount)),
                selected: amount == _amount,
                onSelected: (_) => setState(() => _amount = amount),
              ),
          ],
        ),
      ],
    ];
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
      );
}
