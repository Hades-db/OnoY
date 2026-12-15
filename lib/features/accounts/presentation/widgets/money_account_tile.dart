import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/money_account.dart';
import '../../../../shared/widgets/surface_card.dart';

String? _maskedNumber(MoneyAccount account) {
  final tail = account.numberTail;
  return tail == null ? null : '•••• $tail'.trim();
}

/// Карта в виде пластиковой, остальные счета — строкой.
class MoneyAccountTile extends StatelessWidget {
  const MoneyAccountTile({
    super.key,
    required this.account,
    required this.onTap,
    required this.onCopy,
  });

  final MoneyAccount account;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => account.kind == MoneyAccountKind.card
      ? _PlasticCard(account: account, onTap: onTap, onCopy: onCopy)
      : _AccountRow(account: account, onTap: onTap, onCopy: onCopy);
}

class _PlasticCard extends StatelessWidget {
  const _PlasticCard({
    required this.account,
    required this.onTap,
    required this.onCopy,
  });

  final MoneyAccount account;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final number = _maskedNumber(account);
    final colors = switch (account.network) {
      CardNetwork.visa => const [Color(0xFF1B3A6B), Color(0xFF2F5FA8)],
      CardNetwork.mastercard => const [Color(0xFF3A2A2A), Color(0xFF7A4030)],
      CardNetwork.elcart => const [Color(0xFF0A5F56), Color(0xFF0D8073)],
      _ => const [Color(0xFF3A4643), Color(0xFF5B6B67)],
    };
    const faded = TextStyle(color: Color(0xD9FFFFFF));

    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        account.isCredit ? 'Кредитная' : 'Дебетовая',
                        style: faded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  account.isCredit
                      ? (account.balance == 0 ? 'Долга нет' : 'Долг по карте')
                      : 'Баланс',
                  style: faded,
                ),
                const SizedBox(height: 2),
                Text(
                  formatAmount(
                    account.isCredit ? account.balance.abs() : account.balance,
                    account.currency,
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Text(number ?? 'Номер не указан', style: faded),
                      if (number != null)
                        IconButton(
                          onPressed: onCopy,
                          tooltip: 'Скопировать номер',
                          color: Colors.white,
                          iconSize: 20,
                          icon: const Icon(Icons.copy_outlined),
                        ),
                      const Spacer(),
                      if (account.network case final network?
                          when network != CardNetwork.other)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            network.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.onTap,
    required this.onCopy,
  });

  final MoneyAccount account;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final number = _maskedNumber(account);
    return SurfaceCard(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.softPrimary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
              switch (account.kind) {
                MoneyAccountKind.card => Icons.credit_card,
                MoneyAccountKind.wallet =>
                  Icons.account_balance_wallet_outlined,
                MoneyAccountKind.savings => Icons.savings_outlined,
                MoneyAccountKind.crypto => Icons.currency_bitcoin,
              },
              color: AppColors.primary),
        ),
        title: Text(
          formatAmount(account.balance, account.currency),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          number == null ? account.name : '${account.name} · $number',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        trailing: number == null
            ? null
            : IconButton(
                onPressed: onCopy,
                tooltip: 'Скопировать номер',
                icon: const Icon(Icons.copy_outlined, size: 20),
              ),
      ),
    );
  }
}
