import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/bill.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../receipts/presentation/receipt_screen.dart';
import 'utility_icon.dart';

/// Запись истории. По нажатию открывает квитанцию в PDF.
class PaymentTile extends StatelessWidget {
  const PaymentTile({super.key, required this.payment});

  final Bill payment;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: ListTile(
        onTap: () => ReceiptScreen.open(context, payment),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: UtilityIcon(type: payment.type),
        // Wrap: при крупном шрифте сумма уходит на новую строку целиком.
        title: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              payment.type.label,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              formatMoney(payment.amount),
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        subtitle: Text(
          '${formatPeriod(payment.period)} · ${payment.propertyName}\n'
          'Оплачено ${formatDate(payment.paidAt!)}',
          style: TextStyle(color: context.colors.textSecondary),
        ),
        trailing: Icon(
          Icons.picture_as_pdf_outlined,
          color: context.colors.primary,
          semanticLabel: 'Квитанция PDF',
        ),
      ),
    );
  }
}
