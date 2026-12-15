import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/currency.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../domain/account_totals.dart';
import '../accounts_controller.dart';

/// Общий баланс: крупно сомы (или первая валюта), ниже остальные валюты.
class TotalBalanceCard extends StatelessWidget {
  const TotalBalanceCard({super.key, required this.controller, this.onTap});

  final AccountsController controller;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final totals = totalsByCurrency(controller.accounts).entries.toList();
        final (main, details) = switch (totals) {
          _ when controller.isLoading => ('…', ''),
          _ when controller.error != null => ('Не удалось загрузить', ''),
          [] => (
              formatAmount(0, Currency.kgs),
              'Добавьте карту, кошелёк или счёт',
            ),
          [final first, ...final rest] => (
              formatAmount(first.value, first.key),
              rest.map((e) => formatAmount(e.value, e.key)).join('  ·  '),
            ),
        };

        return SurfaceCard(
          child: ListTile(
            onTap: onTap,
            contentPadding: const EdgeInsets.fromLTRB(20, 12, 14, 12),
            title: const Text(
              'Баланс всех счетов',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  main,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    details,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
            trailing: onTap == null ? null : const Icon(Icons.chevron_right),
          ),
        );
      },
    );
  }
}
