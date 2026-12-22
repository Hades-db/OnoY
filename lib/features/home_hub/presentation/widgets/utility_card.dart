import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/bill.dart';
import '../../../../shared/models/utility_account.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../domain/bill_summary.dart';
import 'utility_icon.dart';

/// Плитка услуги в сетке главного экрана.
class UtilityCard extends StatelessWidget {
  const UtilityCard({
    super.key,
    required this.type,
    required this.account,
    required this.bills,
    required this.onTap,
  });

  final UtilityType type;
  final UtilityAccount? account;
  final List<Bill> bills;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final account = this.account;
    final status = account == null ? null : statusOf(bills);
    final now = DateTime.now();
    final isOverdue = bills.any((bill) => bill.isOverdue(now));
    final details = [
      if (account != null) ...[
        if (account.provider.isNotEmpty) account.provider,
        if (account.accountNumber.isNotEmpty) account.maskedNumber,
      ],
    ].join(' · ');
    final (amount, amountColor) = switch (status) {
      null => ('Подключить', context.colors.primary),
      BillStatus.noBills => ('Нет начислений', context.colors.textSecondary),
      BillStatus.due => (
          formatMoney(totalDue(bills)),
          context.colors.textPrimary
        ),
      BillStatus.paid => (formatMoney(0), context.colors.paid),
    };

    return SurfaceCard(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UtilityIcon(type: type),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: switch (status) {
                        BillStatus.due => _Badge(
                            isOverdue ? 'Просрочено' : 'Долг',
                            color: context.colors.due,
                            background: context.colors.dueSoft,
                          ),
                        BillStatus.paid => _Badge(
                            'Оплачено',
                            color: context.colors.paid,
                            background: context.colors.paidSoft,
                          ),
                        _ => null,
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                account?.name ?? type.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                account == null ? 'Счёт не привязан' : details,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amount,
                  style: TextStyle(
                    color: amountColor,
                    fontSize: status == BillStatus.due ? 17 : 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.color, required this.background});

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
