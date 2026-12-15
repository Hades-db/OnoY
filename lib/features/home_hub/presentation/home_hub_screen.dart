import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/property.dart';
import '../../../shared/models/utility_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/inline_error.dart';
import '../../../shared/widgets/section_title.dart';
import '../../accounts/presentation/accounts_controller.dart';
import '../../accounts/presentation/widgets/total_balance_card.dart';
import '../data/billing_repository.dart';
import '../data/property_repository.dart';
import '../domain/bill_summary.dart';
import 'payment_history_screen.dart';
import 'utility_details_screen.dart';
import 'widgets/payment_tile.dart';
import 'widgets/property_dialog.dart';
import 'widgets/property_selector.dart';
import 'widgets/utility_account_dialog.dart';
import 'widgets/utility_card.dart';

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
    _loadProperties();
  }

  @override
  void dispose() {
    widget.billsChanged.removeListener(_reloadBills);
    super.dispose();
  }

  Future<void> _reloadBills() async {
    try {
      final bills = await _billing.getBills();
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
      final bills = await _billing.getBills();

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

    final draft = await showDialog<UtilityAccountDraft>(
      context: context,
      builder: (context) => UtilityAccountDialog(type: type),
    );
    if (draft == null) return;

    try {
      await _repository.saveUtilityAccount(
        propertyId: property.id,
        type: type,
        provider: draft.provider,
        accountNumber: draft.accountNumber,
      );
      final accounts = await _repository.getUtilityAccounts(property.id);
      if (!mounted || _selectedPropertyId != property.id) return;
      setState(() {
        _accounts = accounts;
        _accountsError = null;
      });
    } catch (error) {
      _showError('Не удалось сохранить лицевой счёт: $error');
    }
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
      final bills = await _billing.getBills();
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
          const SizedBox(height: 12),
          TotalBalanceCard(
            controller: widget.accounts,
            onTap: widget.onOpenAccounts,
          ),
          if (property != null) ...[
            const SizedBox(height: 18),
            ..._utilities(property),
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

  List<Widget> _utilities(Property property) {
    final bills = _bills.where((b) => b.propertyId == property.id).toList();
    final status = statusOf(bills);
    final allDue = totalDue(_bills);

    return [
      SectionTitle(
        'Коммунальные счета',
        trailing: switch (status) {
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
      if (_properties.length > 1 && allDue > totalDue(bills)) ...[
        const SizedBox(height: 2),
        Text(
          'По всем объектам: ${formatMoney(allDue)}',
          style: TextStyle(color: context.colors.textSecondary),
        ),
      ],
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
        for (var i = 0; i < UtilityType.values.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _utilityCard(UtilityType.values[i])),
                  const SizedBox(width: 10),
                  Expanded(child: _utilityCard(UtilityType.values[i + 1])),
                ],
              ),
            ),
          ),
    ];
  }

  Widget _utilityCard(UtilityType type) {
    final account = _accounts.where((a) => a.type == type).firstOrNull;
    return UtilityCard(
      type: type,
      account: account,
      bills: [
        for (final bill in _bills)
          if (bill.accountId == account?.id) bill,
      ],
      onTap: () =>
          account == null ? _connectUtility(type) : _openUtility(account),
    );
  }
}
