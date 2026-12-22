import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/inline_error.dart';
import '../../../shared/widgets/surface_card.dart';
import '../data/billing_repository.dart';
import '../domain/bill_summary.dart';
import 'widgets/account_number_button.dart';
import 'widgets/due_date_text.dart';
import 'widgets/utility_icon.dart';

/// Всё неоплаченное по всем объектам, ближайшие сроки первыми.
class DueBillsScreen extends StatefulWidget {
  const DueBillsScreen({super.key, this.billing});

  final BillingRepository? billing;

  @override
  State<DueBillsScreen> createState() => _DueBillsScreenState();
}

class _DueBillsScreenState extends State<DueBillsScreen> {
  late final _billing = widget.billing ?? BillingRepository();

  List<Bill>? _bills;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bills = unpaidBills(await _billing.getBills());
      if (!mounted) return;
      setState(() {
        _bills = bills;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _setPaid(Bill bill, DateTime? paidAt) async {
    try {
      await _billing.setPaidAt(bill.id, paidAt);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить: $error')),
      );
      return;
    }
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (paidAt == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Оплачено: ${bill.name}'),
        persist: false,
        action: SnackBarAction(
          label: 'Отменить',
          onPressed: () {
            if (mounted) _setPaid(bill, null);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bills = _bills;
    final error = _error;
    return Scaffold(
      appBar: AppBar(title: const Text('К оплате')),
      body: bills == null && error == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                if (error != null)
                  InlineError(
                    message: 'Не удалось загрузить данные: $error',
                    onRetry: _load,
                  )
                else if (bills!.isEmpty)
                  const InfoCard(
                    icon: Icons.check_circle_outline,
                    title: 'Всё оплачено',
                    message: 'Неоплаченных начислений нет.',
                  )
                else ...[
                  Text(
                    formatMoney(totalDue(bills)),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: context.colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 16),
                  for (final bill in bills) ...[
                    _BillCard(
                      key: ValueKey(bill.id),
                      bill: bill,
                      onPaid: () => _setPaid(bill, DateTime.now()),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
    );
  }
}

class _BillCard extends StatelessWidget {
  const _BillCard({super.key, required this.bill, required this.onPaid});

  final Bill bill;
  final VoidCallback onPaid;

  @override
  Widget build(BuildContext context) {
    final secondary = TextStyle(color: context.colors.textSecondary);
    return SurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UtilityIcon(type: bill.type),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill.name,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${bill.periodLabel} · ${bill.propertyName}',
                        style: secondary,
                      ),
                      if (bill.dueDate != null) DueDateText(bill: bill),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              formatMoney(bill.amount),
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PaidButton(onPressed: onPaid),
                if (bill.accountNumber.isNotEmpty)
                  AccountNumberButton(bill.accountNumber),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
