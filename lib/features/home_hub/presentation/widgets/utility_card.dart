import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/bill.dart';
import '../../../../shared/models/utility_account.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../domain/bill_summary.dart';
import 'utility_icon.dart';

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
    final (status, statusColor) = account == null
        ? ('Подключить', AppColors.primary)
        : switch (statusOf(bills)) {
            BillStatus.noBills => ('Нет начислений', AppColors.textSecondary),
            BillStatus.due => (formatMoney(totalDue(bills)), AppColors.due),
            BillStatus.paid => ('Оплачено', AppColors.primary),
          };

    return SurfaceCard(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: UtilityIcon(type: type),
        title: Text(
          type.label,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          account == null
              ? 'Счёт не привязан'
              : '${account.provider} · ${account.maskedNumber}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        trailing: Text(
          status,
          style: TextStyle(
            color: statusColor,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
