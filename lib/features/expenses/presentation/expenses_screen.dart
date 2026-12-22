import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/property.dart';
import '../../../shared/widgets/bar_chart.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/section_title.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../home_hub/presentation/widgets/utility_icon.dart';
import '../domain/expense_summary.dart';

/// Сколько уходит на дом: по месяцам и по услугам.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({
    super.key,
    required this.bills,
    required this.properties,
    this.now,
  });

  final List<Bill> bills;
  final List<Property> properties;

  /// Подменяется в тестах.
  final DateTime? now;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  late final int _currentYear = (widget.now ?? DateTime.now()).year;
  late int _year = _currentYear;

  /// Номер столбика от 0; null — показан весь год.
  int? _month;
  int? _propertyId;

  late final int _firstYear = widget.bills
      .map((bill) => bill.paidAt?.year ?? _currentYear)
      .fold(_currentYear, (min, year) => year < min ? year : min);
  late final int _lastYear = widget.bills
      .map((bill) => bill.paidAt?.year ?? _currentYear)
      .fold(_currentYear, (max, year) => year > max ? year : max);

  void _showYear(int year) => setState(() {
        _year = year;
        _month = null;
      });

  String _monthName(int index) => formatPeriod(DateTime(_year, index + 1));

  @override
  Widget build(BuildContext context) {
    final bills = _propertyId == null
        ? widget.bills
        : widget.bills.where((b) => b.propertyId == _propertyId).toList();
    final months = paidByMonth(bills, _year);
    final total = months.fold(0, (sum, amount) => sum + amount);
    final month = _month;
    final shown = month == null ? total : months[month];
    final services = paidByService(
      bills,
      _year,
      month: month == null ? null : month + 1,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Расходы на дом')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (widget.properties.length > 1) ...[
            _propertyFilter(),
            const SizedBox(height: 12),
          ],
          SurfaceCard(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _yearSwitch(),
                  Text(
                    month == null ? 'Оплачено за год' : _monthName(month),
                    style: TextStyle(color: context.colors.textSecondary),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatMoney(shown),
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (total > 0) ...[
                    const SizedBox(height: 16),
                    BarChart(
                      items: [
                        for (final (index, amount) in months.indexed)
                          BarChartItem(
                            label: shortMonth(index + 1),
                            value: amount.toDouble(),
                            description:
                                '${_monthName(index)}: ${formatMoney(amount)}',
                          ),
                      ],
                      selected: month,
                      onSelect: (index) => setState(() => _month = index),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (services.isEmpty)
            const InfoCard(
              icon: Icons.bar_chart,
              title: 'Платежей нет',
              message: 'Здесь считаются начисления, отмеченные оплаченными, '
                  'по дате оплаты.',
            )
          else ...[
            const SectionTitle('На что ушло'),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                children: [
                  for (final service in services) _ServiceRow(service, shown),
                ],
              ),
            ),
          ],
          if (month == null && total > 0) ...[
            const SizedBox(height: 20),
            const SectionTitle('По месяцам'),
            const SizedBox(height: 10),
            SurfaceCard(
              child: Column(
                children: [
                  for (final (index, amount)
                      in months.indexed.toList().reversed)
                    if (amount > 0)
                      ListTile(
                        dense: true,
                        title: Text(
                          _monthName(index),
                          style: const TextStyle(fontSize: 14),
                        ),
                        trailing: Text(
                          formatMoney(amount),
                          style: const TextStyle(fontSize: 14),
                        ),
                        onTap: () => setState(() => _month = index),
                      ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _yearSwitch() {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$_year год',
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Предыдущий год',
          onPressed: _year > _firstYear ? () => _showYear(_year - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: 'Следующий год',
          onPressed: _year < _lastYear ? () => _showYear(_year + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _propertyFilter() {
    return Wrap(
      spacing: 8,
      children: [
        for (final (id, name) in [
          (null, 'Все объекты'),
          for (final property in widget.properties)
            (property.id, property.name),
        ])
          ChoiceChip(
            label: Text(name),
            selected: id == _propertyId,
            onSelected: (_) => setState(() => _propertyId = id),
          ),
      ],
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow(this.service, this.total);

  final ExpenseShare service;
  final int total;

  @override
  Widget build(BuildContext context) {
    final share = service.amount / total;
    final percent = share < 0.01 ? 'меньше 1 %' : '${(share * 100).round()} %';
    final primary = TextStyle(
      color: context.colors.textPrimary,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          UtilityIcon(type: service.type),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 12,
                    children: [
                      Text(service.name, style: primary),
                      Text(formatMoney(service.amount), style: primary),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: share,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: context.colors.primary,
                    backgroundColor: context.colors.softPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  percent,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
