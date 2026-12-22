import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/property.dart';
import '../../../shared/models/utility_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/inline_error.dart';
import '../../../shared/widgets/section_title.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../accounts/presentation/accounts_controller.dart';
import '../../accounts/presentation/widgets/total_balance_card.dart';
import '../../expenses/domain/expense_summary.dart';
import '../../expenses/presentation/expenses_screen.dart';
import '../data/billing_repository.dart';
import '../data/property_repository.dart';
import '../domain/bill_summary.dart';
import 'due_bills_screen.dart';
import 'payment_history_screen.dart';
import 'utility_account_form_screen.dart';
import 'utility_details_screen.dart';
import 'widgets/nav_card.dart';
import 'widgets/payment_tile.dart';
import 'widgets/property_dialog.dart';
import 'widgets/property_selector.dart';
import 'widgets/utility_card.dart';
import 'widgets/utility_type_sheet.dart';

class HomeHubScreen extends StatefulWidget {
  const HomeHubScreen({
    super.key,
    required this.accounts,
    required this.onOpenAccounts,
    required this.billsChanged,
  });

  final AccountsController accounts;
  final VoidCallback onOpenAccounts;

  /// Сообщает, что начисления изменились вне этого экрана: через QR-сканер.
  final Listenable billsChanged;

  @override
  State<HomeHubScreen> createState() => _HomeHubScreenState();
}

class _HomeHubScreenState extends State<HomeHubScreen> {
  static const _recentPaymentsCount = 3;

  /// Что предложить, пока в разделе ничего не подключено.
  static const _suggestedTypes = {
    UtilityCategory.utilities: [
      UtilityType.electricity,
      UtilityType.gas,
      UtilityType.coldWater,
      UtilityType.waste,
      UtilityType.internet,
    ],
    UtilityCategory.taxes: [UtilityType.propertyTax],
  };

  final _repository = PropertyRepository();
  final _billing = BillingRepository();

  List<Property> _properties = [];
  List<UtilityAccount> _accounts = [];

  /// Начисления по всем объектам: из них считаются и долг, и история.
  List<Bill> _bills = [];
  int? _selectedPropertyId;
  bool _isLoading = true;
  bool _areAccountsLoading = false;
  String? _propertiesError;
  String? _accountsError;

  /// Приложение могли не закрывать до следующего месяца.
  late final AppLifecycleListener _lifecycle;

  Property? get _selectedProperty {
    for (final property in _properties) {
      if (property.id == _selectedPropertyId) return property;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    widget.billsChanged.addListener(_reloadBills);
    _lifecycle = AppLifecycleListener(onResume: _reloadBills);
    _loadProperties();
  }

  @override
  void dispose() {
    widget.billsChanged.removeListener(_reloadBills);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<List<Bill>> _fetchBills() async {
    await _billing.createFixedBills(DateTime.now());
    return _billing.getBills();
  }

  Future<void> _reloadBills() async {
    try {
      final bills = await _fetchBills();
      if (mounted) setState(() => _bills = bills);
    } catch (error) {
      _showError('Не удалось обновить данные: $error');
    }
  }

  Future<void> _loadProperties({int? preferredPropertyId}) async {
    setState(() {
      _isLoading = true;
      _propertiesError = null;
      _accountsError = null;
    });

    try {
      final properties = await _repository.getProperties();
      Property? selected;
      for (final property in properties) {
        if (property.id == preferredPropertyId) {
          selected = property;
          break;
        }
      }
      selected ??= properties.isEmpty ? null : properties.first;

      final accounts = selected == null
          ? <UtilityAccount>[]
          : await _repository.getUtilityAccounts(selected.id);
      final bills = await _fetchBills();

      if (!mounted) return;
      setState(() {
        _properties = properties;
        _selectedPropertyId = selected?.id;
        _accounts = accounts;
        _bills = bills;
        _isLoading = false;
        _areAccountsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _areAccountsLoading = false;
        _propertiesError = error.toString();
      });
    }
  }

  Future<void> _selectProperty(Property property) async {
    setState(() {
      _selectedPropertyId = property.id;
      _accounts = [];
      _accountsError = null;
      _areAccountsLoading = true;
    });

    try {
      final accounts = await _repository.getUtilityAccounts(property.id);
      if (!mounted || _selectedPropertyId != property.id) return;
      setState(() {
        _accounts = accounts;
        _areAccountsLoading = false;
      });
    } catch (error) {
      if (!mounted || _selectedPropertyId != property.id) return;
      setState(() {
        _areAccountsLoading = false;
        _accountsError = error.toString();
      });
    }
  }

  Future<void> _addProperty() async {
    final draft = await showDialog<PropertyDraft>(
      context: context,
      builder: (context) => const PropertyDialog(),
    );
    if (draft == null) return;

    try {
      final propertyId = await _repository.addProperty(
        name: draft.name,
        address: draft.address,
      );
      await _loadProperties(preferredPropertyId: propertyId);
    } catch (error) {
      _showError('Не удалось сохранить объект: $error');
    }
  }

  Future<void> _connectUtility(UtilityType type) async {
    final property = _selectedProperty;
    if (property == null) return;

    final draft = await Navigator.of(context).push(
      MaterialPageRoute<UtilityAccountDraft>(
        builder: (_) => UtilityAccountFormScreen(type: type),
      ),
    );
    if (draft == null) return;

    try {
      await _repository.addUtilityAccount(property.id, draft);
      final accounts = await _repository.getUtilityAccounts(property.id);
      final bills = await _fetchBills();
      if (!mounted || _selectedPropertyId != property.id) return;
      setState(() {
        _accounts = accounts;
        _bills = bills;
        _accountsError = null;
      });
    } catch (error) {
      _showError('Не удалось сохранить: $error');
    }
  }

  Future<void> _chooseUtility(UtilityCategory category) async {
    final type = await showUtilityTypeSheet(context, category);
    if (type != null && mounted) await _connectUtility(type);
  }

  Future<void> _openDueBills() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DueBillsScreen()),
    );
    if (mounted) await _reloadBills();
  }

  void _openExpenses() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExpensesScreen(bills: _bills, properties: _properties),
      ),
    );
  }

  Future<void> _openUtility(UtilityAccount account) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UtilityDetailsScreen(account: account),
      ),
    );
    if (!mounted) return;
    // Без индикатора загрузки, чтобы не сбивать прокрутку при возврате.
    try {
      final accounts = await _repository.getUtilityAccounts(account.propertyId);
      final bills = await _fetchBills();
      if (!mounted) return;
      setState(() {
        _bills = bills;
        if (_selectedPropertyId == account.propertyId) _accounts = accounts;
      });
    } catch (error) {
      _showError('Не удалось обновить данные: $error');
    }
  }

  Future<void> _openProperties() async {
    final choice = await showPropertySheet(
      context,
      properties: _properties,
      selectedId: _selectedPropertyId,
    );
    if (choice == null || !mounted) return;
    final (action, property) = choice;
    await switch (action) {
      PropertyAction.select => _selectProperty(property),
      PropertyAction.edit => _editProperty(property),
      PropertyAction.delete => _deleteProperty(property),
    };
  }

  Future<void> _editProperty(Property property) async {
    final draft = await showDialog<PropertyDraft>(
      context: context,
      builder: (_) => PropertyDialog(property: property),
    );
    if (draft == null) return;
    try {
      await _repository.updateProperty(
        property.id,
        name: draft.name,
        address: draft.address,
      );
      await _loadProperties(preferredPropertyId: _selectedPropertyId);
    } catch (error) {
      _showError('Не удалось изменить объект: $error');
    }
  }

  Future<void> _deleteProperty(Property property) async {
    final count = _bills.where((b) => b.propertyId == property.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Удалить «${property.name}»?'),
        content: Text(
          'Вместе с объектом навсегда удалятся его лицевые счета, показания '
          'и история платежей. Начислений в нём: $count.',
        ),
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
    if (confirmed != true) return;
    try {
      await _repository.deleteProperty(property.id);
      await _loadProperties(preferredPropertyId: _selectedPropertyId);
    } catch (error) {
      _showError('Не удалось удалить объект: $error');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final payments = paymentHistory(_bills);
    final property = _selectedProperty;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_propertiesError != null)
            InlineError(
              message: 'Не удалось загрузить объекты: $_propertiesError',
              onRetry: _loadProperties,
            )
          else if (property == null) ...[
            const InfoCard(
              icon: Icons.home_work_outlined,
              title: 'Добавьте первый объект',
              message: 'Квартиру, дом или офис — всё, за что вы платите '
                  'коммунальные счета.',
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _addProperty,
                icon: const Icon(Icons.add_home_work_outlined),
                label: const Text('Добавить объект'),
              ),
            ),
          ] else
            PropertySelector(
              selected: property,
              onOpen: _openProperties,
              onAdd: _addProperty,
            ),
          if (_bills.any((bill) => !bill.isPaid)) ...[
            const SizedBox(height: 12),
            _dueCard(),
          ],
          const SizedBox(height: 12),
          TotalBalanceCard(
            controller: widget.accounts,
            onTap: widget.onOpenAccounts,
          ),
          if (property != null) ...[
            for (final category in UtilityCategory.values) ...[
              const SizedBox(height: 18),
              ..._utilities(property, category),
            ],
          ],
          if (payments.isNotEmpty) ...[
            const SizedBox(height: 18),
            NavCard(
              icon: Icons.bar_chart,
              title: 'Расходы в этом месяце',
              value: formatMoney(paidInMonth(_bills, DateTime.now())),
              onTap: _openExpenses,
            ),
          ],
          const SizedBox(height: 18),
          SectionTitle(
            'История платежей',
            trailing: payments.length <= _recentPaymentsCount
                ? null
                : TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PaymentHistoryScreen(payments: payments),
                      ),
                    ),
                    child: Text('Все (${payments.length})'),
                  ),
          ),
          const SizedBox(height: 10),
          if (payments.isEmpty)
            const InfoCard(
              icon: Icons.receipt_long_outlined,
              title: 'История пока пуста',
              message: 'Здесь появятся начисления, отмеченные оплаченными.',
            ),
          for (final payment in payments.take(_recentPaymentsCount))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PaymentTile(payment: payment),
            ),
        ],
      ),
    );
  }

  Widget _dueCard() {
    final unpaid = unpaidBills(_bills);
    final now = DateTime.now();
    final overdue = unpaid.where((bill) => bill.isOverdue(now)).length;
    final nearest = unpaid.first.dueDate;
    final count = formatCount(
      unpaid.length,
      'начисление',
      'начисления',
      'начислений',
    );
    return NavCard(
      icon: Icons.event_outlined,
      title: 'К оплате: $count',
      value: formatMoney(totalDue(unpaid)),
      isUrgent: overdue > 0,
      note: overdue > 0
          ? 'Просрочено: $overdue'
          : nearest == null
              ? null
              : 'Ближайший срок — ${formatDate(nearest)}',
      onTap: _openDueBills,
    );
  }

  List<Widget> _utilities(Property property, UtilityCategory category) {
    final bills = [
      for (final bill in _bills)
        if (bill.propertyId == property.id && bill.type.category == category)
          bill,
    ];
    final accounts = _accounts.where((a) => a.type.category == category);
    final tiles = [
      for (final account in accounts) _accountCard(account),
      if (accounts.isEmpty)
        for (final type in _suggestedTypes[category]!)
          UtilityCard(
            type: type,
            account: null,
            bills: const [],
            onTap: () => _connectUtility(type),
          ),
      _AddCard(
        label: category == UtilityCategory.taxes
            ? 'Добавить налог'
            : 'Добавить услугу',
        onTap: () => _chooseUtility(category),
      ),
    ];

    return [
      SectionTitle(
        category.label,
        trailing: switch (statusOf(bills)) {
          BillStatus.noBills => null,
          BillStatus.due => Text(
              'К оплате: ${formatMoney(totalDue(bills))}',
              style: TextStyle(
                color: context.colors.due,
                fontWeight: FontWeight.w700,
              ),
            ),
          BillStatus.paid => Text(
              'Всё оплачено',
              style: TextStyle(
                color: context.colors.paid,
                fontWeight: FontWeight.w700,
              ),
            ),
        },
      ),
      const SizedBox(height: 10),
      if (_accountsError != null)
        InlineError(
          message: 'Не удалось загрузить лицевые счета: $_accountsError',
          onRetry: () => _selectProperty(property),
        )
      else if (_areAccountsLoading)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        )
      else
        for (var i = 0; i < tiles.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tiles[i]),
                  const SizedBox(width: 10),
                  Expanded(
                    child: tiles.elementAtOrNull(i + 1) ?? const SizedBox(),
                  ),
                ],
              ),
            ),
          ),
    ];
  }

  Widget _accountCard(UtilityAccount account) => UtilityCard(
        type: account.type,
        account: account,
        bills: [
          for (final bill in _bills)
            if (bill.accountId == account.id) bill,
        ],
        onTap: () => _openUtility(account),
      );
}

class _AddCard extends StatelessWidget {
  const _AddCard({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, color: context.colors.primary),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
