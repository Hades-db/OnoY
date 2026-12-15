import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/bill.dart';
import '../../../../shared/widgets/surface_card.dart';
import 'utility_icon.dart';

class PaymentTile extends StatelessWidget {
  const PaymentTile({super.key, required this.payment});

  final Bill payment;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: UtilityIcon(type: payment.type),
        title: Text(
          '${payment.type.label} · ${formatPeriod(payment.period)}',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${payment.propertyName} · оплачено ${formatDate(payment.paidAt!)}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        trailing: Text(
          formatMoney(payment.amount),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
