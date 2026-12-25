import 'package:flutter/material.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/meter_reading.dart';
import '../../../shared/models/utility_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/bar_chart.dart';
import '../../../shared/widgets/inline_error.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../receipts/presentation/receipt_screen.dart';
import '../data/billing_repository.dart';
import '../data/property_repository.dart';
import '../domain/bill_summary.dart';
import '../domain/meter_usage.dart';
import '../domain/usage_cost.dart';
import 'utility_account_form_screen.dart';
import 'widgets/account_number_button.dart';
import 'widgets/bill_dialog.dart';
import 'widgets/due_date_text.dart';
import 'widgets/reading_dialog.dart';

/// Одна услуга: начисления, их оплата и показания счётчика.
class UtilityDetailsScreen extends StatefulWidget {
  const UtilityDetailsScreen({super.key, required this.account, this.database});

  final UtilityAccount account;

  /// Подменяется в тестах.
  final AppDatabase? database;

  @override
  State<UtilityDetailsScreen> createState() => _UtilityDetailsScreenState();
}

class _UtilityDetailsScreenState extends State<UtilityDetailsScreen> {
  late final _billing = BillingRepository(database: widget.database);
  late final _properties = PropertyRepository(database: widget.database);

  late UtilityAccount _account = widget.account;
  List<Bill> _bills = [];
  List<MeterReading> _readings = [];
  bool _isLoading = true;
  String? _error;

  /// Выбранный столбик на графике расхода.
  int? _selectedUsage;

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
        _selectedUsage = null;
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
  /// false, если сохранить не удалось.
  Future<bool> _change(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить изменения: $error')),
      );
      return false;
    }
    await _load();
    return true;
  }

  Future<void> _editAccount() async {
    final draft = await Navigator.of(context).push(
      MaterialPageRoute<UtilityAccountDraft>(
        builder: (_) =>
            UtilityAccountFormScreen(type: _account.type, account: _account),
      ),
    );
    if (draft == null) return;
    await _change(() async {
      await _properties.updateUtilityAccount(_account.id, draft);
      await _billing.createFixedBills(DateTime.now());
      final accounts =
          await _properties.getUtilityAccounts(_account.propertyId);
      _account = accounts.singleWhere((account) => account.id == _account.id);
    });
  }

  Future<void> _deleteAccount() async {
    final confirmed = await _confirm(
      'Удалить «${_account.name}»?',
      'Вместе с услугой навсегда удалятся её начисления, показания и история '
          'платежей. Начислений: ${_bills.length}.',
    );
    if (!confirmed) return;
    final deleted =
        await _change(() => _properties.deleteUtilityAccount(_account.id));
    if (deleted && mounted) Navigator.of(context).pop();
  }

  Future<void> _addBill({int? amount, DateTime? period, String? hint}) async {
    final draft = await showDialog<BillDraft>(
      context: context,
      builder: (_) => BillDialog(
        type: _account.type,
        existing: _bills,
        initialAmount: amount,
        initialPeriod: period,
        hint: hint,
      ),
    );
    if (draft == null) return;
    await _change(
      () => _billing.addBill(
        accountId: _account.id,
        amount: draft.amount,
        period: draft.period,
        dueDate: draft.dueDate,
      ),
    );
  }

  Future<void> _editBill(Bill bill) async {
    final draft = await showDialog<BillDraft>(
      context: context,
      builder: (_) =>
          BillDialog(type: _account.type, bill: bill, existing: _bills),
    );
    if (draft == null) return;
    await _change(
      () => _billing.updateBill(
        bill.id,
        amount: draft.amount,
        period: draft.period,
        dueDate: draft.dueDate,
      ),
    );
  }

  Future<void> _editPaidAt(Bill bill) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: bill.paidAt!.isAfter(now) ? now : bill.paidAt,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Дата оплаты',
    );
    if (date == null) return;
    await _change(() => _billing.setPaidAt(bill.id, date));
  }

  Future<void> _addReading(String unit) async {
    final draft = await showDialog<ReadingDraft>(
      context: context,
      builder: (_) => ReadingDialog(unit: unit, readings: _readings),
    );
    if (draft == null) return;
    var id = 0;
    final saved = await _change(() async {
      id = await _billing.addReading(
        accountId: _account.id,
        value: draft.value,
        takenAt: draft.takenAt,
      );
    });
    if (!saved || !mounted) return;

    // Есть тариф и расход — сразу предлагаем готовое начисление.
    final tariff = _account.tariff;
    if (tariff == null) return;
    final cost = usageCost(
      tariff,
      _readings,
      _readings.indexWhere((reading) => reading.id == id),
    );
    if (cost == null || cost.amount == 0) return;
    final span = cost.months == 1
        ? ''
        : ' за ${formatCount(cost.months, 'месяц', 'месяца', 'месяцев')}';
    await _addBill(
      amount: cost.amount,
      period: DateTime(draft.takenAt.year, draft.takenAt.month),
      hint: 'Расход ${formatReading(cost.used)} $unit$span по вашему тарифу. '
          'Сверьте сумму с квитанцией.',
    );
  }

  Future<bool> _confirm(String title, String message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.colors.due),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _delete(String what, Future<void> Function() action) async {
    if (await _confirm('Удалить $what?', 'Отменить удаление будет нельзя.')) {
      await _change(action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      appBar: AppBar(
        title: Text(_account.name),
        actions: [
          IconButton(
            onPressed: _editAccount,
            tooltip: 'Изменить',
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            onPressed: _deleteAccount,
            tooltip: 'Удалить',
            icon: const Icon(Icons.delete_outline),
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
    final unit = _account.meterUnit;
    return [
      _Summary(account: _account, bills: _bills),
      const SizedBox(height: 24),
      _SectionHeader(title: 'Начисления', onAdd: () => _addBill()),
      if (_bills.isEmpty)
        const InfoCard(
          icon: Icons.receipt_long_outlined,
          title: 'Начислений пока нет',
          message: 'Добавьте сумму из квитанции или уведомления.',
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
        ..._usageChart(unit),
        for (final (index, reading) in _readings.indexed) ...[
          _readingCard(reading, _readings.elementAtOrNull(index + 1), unit),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }

  List<Widget> _usageChart(String unit) {
    final usage = meterUsage(_readings).take(12).toList().reversed.toList();
    if (usage.length < 2) return const [];
    final selected = usage.elementAtOrNull(_selectedUsage ?? usage.length - 1);
    String describe(MeterUsage usage) =>
        '${formatDate(usage.reading.takenAt)}: '
        '${formatReading(usage.used)} $unit';
    return [
      SurfaceCard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Расход между показаниями',
                style: TextStyle(color: context.colors.textSecondary),
              ),
              if (selected != null)
                Text(
                  describe(selected),
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              const SizedBox(height: 12),
              BarChart(
                items: [
                  for (final item in usage)
                    BarChartItem(
                      label: shortMonth(item.reading.takenAt.month),
                      value: item.used,
                      description: describe(item),
                    ),
                ],
                selected: _selectedUsage,
                onSelect: (index) => setState(() => _selectedUsage = index),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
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
                    bill.periodLabel,
                    style: TextStyle(color: context.colors.textSecondary),
                  ),
                ),
                PopupMenuButton<VoidCallback>(
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: () => _editBill(bill),
                      child: const Text('Изменить'),
                    ),
                    if (paidAt != null) ...[
                      PopupMenuItem(
                        value: () => _editPaidAt(bill),
                        child: const Text('Изменить дату оплаты'),
                      ),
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
            if (paidAt == null && bill.dueDate != null) DueDateText(bill: bill),
            const SizedBox(height: 8),
            if (paidAt == null)
              PaidButton(
                onPressed: () => _change(
                  () => _billing.setPaidAt(bill.id, DateTime.now()),
                ),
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
        if (account.provider.isNotEmpty)
          Text(
            account.provider,
            style: TextStyle(color: context.colors.textSecondary),
          ),
        if (account.accountNumber.isNotEmpty)
          Transform.translate(
            // Кнопка без фона: сдвиг ставит значок вровень с остальным текстом.
            offset: const Offset(-12, 0),
            child: AccountNumberButton(account.accountNumber),
          ),
        const SizedBox(height: 4),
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
