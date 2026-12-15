import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/meter_reading.dart';
import '../../../shared/models/utility_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/inline_error.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../receipts/presentation/receipt_screen.dart';
import '../data/billing_repository.dart';
import '../data/property_repository.dart';
import '../domain/bill_summary.dart';
import 'widgets/bill_dialog.dart';
import 'widgets/reading_dialog.dart';
import 'widgets/utility_account_dialog.dart';

/// Одна услуга: начисления, их оплата и показания счётчика.
class UtilityDetailsScreen extends StatefulWidget {
  const UtilityDetailsScreen({super.key, required this.account});

  final UtilityAccount account;

  @override
  State<UtilityDetailsScreen> createState() => _UtilityDetailsScreenState();
}

class _UtilityDetailsScreenState extends State<UtilityDetailsScreen> {
  final _billing = BillingRepository();
  final _properties = PropertyRepository();

  late UtilityAccount _account = widget.account;
  List<Bill> _bills = [];
  List<MeterReading> _readings = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bills = await _billing.getBills(accountId: _account.id);
      final readings = await _billing.getReadings(_account.id);
      if (!mounted) return;
      setState(() {
        _bills = bills;
        _readings = readings;
        _isLoading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = error.toString();
      });
    }
  }

  /// Выполняет изменение в базе и перечитывает экран.
  Future<void> _change(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить изменения: $error')),
      );
      return;
    }
    await _load();
  }

  Future<void> _editAccount() async {
    final draft = await showDialog<UtilityAccountDraft>(
      context: context,
      builder: (_) =>
          UtilityAccountDialog(type: _account.type, account: _account),
    );
    if (draft == null) return;
    await _change(() async {
      await _properties.saveUtilityAccount(
        propertyId: _account.propertyId,
        type: _account.type,
        provider: draft.provider,
        accountNumber: draft.accountNumber,
      );
      _account = UtilityAccount(
        id: _account.id,
        propertyId: _account.propertyId,
        type: _account.type,
        provider: draft.provider,
        accountNumber: draft.accountNumber,
      );
    });
  }

  Future<void> _addBill() async {
    final draft = await showDialog<BillDraft>(
      context: context,
      builder: (_) => const BillDialog(),
    );
    if (draft == null) return;
    await _change(
      () => _billing.addBill(
        accountId: _account.id,
        amount: draft.amount,
        period: draft.period,
      ),
    );
  }

  Future<void> _addReading(String unit) async {
    final value = await showDialog<double>(
      context: context,
      builder: (_) =>
          ReadingDialog(unit: unit, previous: _readings.firstOrNull?.value),
    );
    if (value == null) return;
    await _change(
      () => _billing.addReading(accountId: _account.id, value: value),
    );
  }

  Future<void> _delete(String what, Future<void> Function() action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Удалить $what?'),
        content: const Text('Отменить удаление будет нельзя.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _change(action);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      appBar: AppBar(
        title: Text(_account.type.label),
        actions: [
          IconButton(
            onPressed: _editAccount,
            tooltip: 'Изменить лицевой счёт',
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: error != null
                  ? [
                      InlineError(
                        message: 'Не удалось загрузить данные: $error',
                        onRetry: _load,
                      ),
                    ]
                  : _content(),
            ),
    );
  }

  List<Widget> _content() {
    final unit = _account.type.meterUnit;
    return [
      _Summary(account: _account, bills: _bills),
      const SizedBox(height: 24),
      _SectionHeader(title: 'Начисления', onAdd: _addBill),
      if (_bills.isEmpty)
        const InfoCard(
          icon: Icons.receipt_long_outlined,
          title: 'Начислений пока нет',
          message: 'Добавьте сумму из квитанции.',
        ),
      for (final bill in _bills) ...[
        _billCard(bill),
        const SizedBox(height: 10),
      ],
      if (unit != null) ...[
        const SizedBox(height: 14),
        _SectionHeader(
          title: 'Показания счётчика',
          onAdd: () => _addReading(unit),
        ),
        if (_readings.isEmpty)
          const InfoCard(
            icon: Icons.speed_outlined,
            title: 'Показаний пока нет',
            message: 'Внесите первое, чтобы видеть расход.',
          ),
        for (final (index, reading) in _readings.indexed) ...[
          _readingCard(reading, _readings.elementAtOrNull(index + 1), unit),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }

  Widget _billCard(Bill bill) {
    final paidAt = bill.paidAt;
    return SurfaceCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatPeriod(bill.period),
                    style: TextStyle(color: context.colors.textSecondary),
                  ),
                ),
                PopupMenuButton<VoidCallback>(
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    if (paidAt != null) ...[
                      PopupMenuItem(
                        value: () => ReceiptScreen.open(context, bill),
                        child: const Text('Квитанция PDF'),
                      ),
                      PopupMenuItem(
                        value: () =>
                            _change(() => _billing.setPaidAt(bill.id, null)),
                        child: const Text('Вернуть в неоплаченные'),
                      ),
                    ],
                    PopupMenuItem(
                      value: () => _delete(
                        'начисление',
                        () => _billing.deleteBill(bill.id),
                      ),
                      child: const Text('Удалить'),
                    ),
                  ],
                ),
              ],
            ),
            Text(
              formatMoney(bill.amount),
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (paidAt == null)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: BrandColors.amber,
                  foregroundColor: BrandColors.onAmber,
                ),
                onPressed: () => _change(
                  () => _billing.setPaidAt(bill.id, DateTime.now()),
                ),
                icon: const Icon(Icons.check),
                label: const Text('Отметить оплаченным'),
              )
            else
              Text(
                'Оплачено ${formatDate(paidAt)}',
                style: TextStyle(
                  color: context.colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _readingCard(
    MeterReading reading,
    MeterReading? previous,
    String unit,
  ) {
    final used = previous == null ? null : reading.value - previous.value;
    final usage = switch (used) {
      null => 'первое показание',
      < 0 => 'новый счётчик',
      _ => 'расход ${formatReading(used)} $unit',
    };
    return SurfaceCard(
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 16, right: 4),
        title: Text('${formatReading(reading.value)} $unit'),
        subtitle: Text('${formatDate(reading.takenAt)} · $usage'),
        trailing: IconButton(
          onPressed: () => _delete(
            'показание',
            () => _billing.deleteReading(reading.id),
          ),
          tooltip: 'Удалить показание',
          icon: const Icon(Icons.delete_outline),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.account, required this.bills});

  final UtilityAccount account;
  final List<Bill> bills;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (statusOf(bills)) {
      BillStatus.noBills => ('Нет начислений', context.colors.textSecondary),
      BillStatus.due => (formatMoney(totalDue(bills)), context.colors.due),
      BillStatus.paid => ('Оплачено', context.colors.paid),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${account.provider} · л/с ${account.accountNumber}',
          style: TextStyle(color: context.colors.textSecondary),
        ),
        const SizedBox(height: 8),
        Text(
          text,
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onAdd});

  final String title;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          TextButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Добавить'),
          ),
        ],
      ),
    );
  }
}
