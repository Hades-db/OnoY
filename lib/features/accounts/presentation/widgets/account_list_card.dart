import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/money_account.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../domain/brand_colors.dart';

/// Одна карточка с заголовком и списком счетов: слева название, справа баланс.
class AccountListCard extends StatelessWidget {
  const AccountListCard({
    super.key,
    required this.title,
    required this.accounts,
    required this.onTap,
  });

  final String title;
  final List<MoneyAccount> accounts;
  final ValueChanged<MoneyAccount> onTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: SectionTitle(title),
          ),
          for (final (index, account) in accounts.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: context.colors.border,
              ),
            _Row(account: account, onTap: () => onTap(account)),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.account, required this.onTap});

  final MoneyAccount account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tail = account.numberTail;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: brandByName(account.name)?.$1 ?? colors.primary,
                  // В тёмной теме тёмные цвета банков сливались бы с фоном.
                  border: Border.all(color: colors.border),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                // Wrap: при крупном шрифте баланс уходит на новую строку.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: account.name,
                        children: [
                          if (tail != null)
                            TextSpan(
                              text: '  •••• $tail'.trimRight(),
                              style: TextStyle(color: colors.textSecondary),
                            ),
                        ],
                      ),
                      style: TextStyle(color: colors.textPrimary, fontSize: 14),
                    ),
                    Text(
                      formatAmount(account.balance, account.currency),
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
