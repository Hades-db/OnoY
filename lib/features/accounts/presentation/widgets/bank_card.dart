import 'package:flutter/material.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/money_account.dart';
import '../../domain/brand_colors.dart';

/// Банковская карта: название и система, баланс, номер и «Копировать».
class BankCard extends StatelessWidget {
  const BankCard({
    super.key,
    required this.account,
    required this.onTap,
    required this.onCopy,
  });

  final MoneyAccount account;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final (start, end) = cardGradient(account);
    final tail = account.numberTail;
    final network = account.network;
    final amount = formatAmount(account.balance.abs(), account.currency);
    final balance = switch (account) {
      MoneyAccount(isCredit: true, balance: 0) => 'Долга нет',
      MoneyAccount(isCredit: true) => 'Долг $amount',
      _ => formatAmount(account.balance, account.currency),
    };

    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [start, end],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white, fontSize: 13),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${account.name} • '
                          '${account.isCredit ? 'Кредитная' : 'Дебетовая'}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (network != null && network != CardNetwork.other) ...[
                        const SizedBox(width: 12),
                        Text(
                          network.label.toUpperCase(),
                          semanticsLabel: network.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      balance,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tail == null
                                ? 'Номер не указан'
                                : '•••• •••• •••• $tail'.trim(),
                            semanticsLabel: tail == null
                                ? null
                                : 'Номер заканчивается на $tail',
                            style: TextStyle(
                              letterSpacing: tail == null ? null : 1,
                            ),
                          ),
                        ),
                        if (tail != null)
                          TextButton(
                            onPressed: onCopy,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: const Color(0x33FFFFFF),
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: const Text('Копировать'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
