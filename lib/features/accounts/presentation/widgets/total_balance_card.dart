import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/currency.dart';
import '../../../../shared/models/money_account.dart';
import '../../domain/account_totals.dart';
import '../accounts_controller.dart';

/// Общий баланс: крупно сомы (или первая валюта) с разбивкой на карты и
/// остальные счета, ниже прочие валюты.
class TotalBalanceCard extends StatelessWidget {
  const TotalBalanceCard({super.key, required this.controller, this.onTap});

  final AccountsController controller;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.primaryDark],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 13),
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Общий баланс по всем счетам и картам'),
                    const SizedBox(height: 4),
                    ..._content(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content() {
    if (controller.isLoading) return [_sum('…')];
    if (controller.error != null) return [_sum('Не удалось загрузить')];

    final accounts = controller.accounts;
    final totals = totalsByCurrency(accounts).entries.toList();
    if (totals.isEmpty) {
      return [
        _sum(formatAmount(0, Currency.kgs)),
        const Text('Добавьте карту, кошелёк или счёт'),
      ];
    }

    final main = totals.first;
    final ofMain = accounts.where((a) => a.currency == main.key);
    int subtotal(bool Function(MoneyAccount) test) =>
        ofMain.where(test).fold(0, (sum, a) => sum + a.balance);
    final cards = subtotal((a) => a.kind == MoneyAccountKind.card);
    final others = subtotal((a) => a.kind != MoneyAccountKind.card);

    return [
      _sum(formatAmount(main.value, main.key)),
      Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          Text('Карты: ${formatAmount(cards, main.key)}'),
          Text('Кошельки и счета: ${formatAmount(others, main.key)}'),
        ],
      ),
      if (totals.length > 1) ...[
        const SizedBox(height: 4),
        Text(
          'Ещё: ${totals.skip(1).map((e) => formatAmount(e.value, e.key)).join(' · ')}',
        ),
      ],
    ];
  }

  Widget _sum(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
}
