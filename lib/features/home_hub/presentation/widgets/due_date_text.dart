import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/bill.dart';

/// «Оплатить до 25.12.2026» или «Срок прошёл 25.12.2026».
class DueDateText extends StatelessWidget {
  const DueDateText({super.key, required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final isOverdue = bill.isOverdue(DateTime.now());
    return Text(
      '${isOverdue ? 'Срок прошёл' : 'Оплатить до'} '
      '${formatDate(bill.dueDate!)}',
      style: TextStyle(
        color: isOverdue ? context.colors.due : context.colors.textSecondary,
        fontWeight: isOverdue ? FontWeight.w700 : null,
      ),
    );
  }
}

class PaidButton extends StatelessWidget {
  const PaidButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: BrandColors.amber,
        foregroundColor: BrandColors.onAmber,
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.check),
      label: const Text('Отметить оплаченным'),
    );
  }
}
