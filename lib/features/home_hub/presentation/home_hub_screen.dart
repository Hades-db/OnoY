import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/bill.dart';
import '../../../shared/models/property.dart';
import '../../../shared/models/utility_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/inline_error.dart';
import '../../accounts/presentation/accounts_controller.dart';
import '../../accounts/presentation/widgets/total_balance_card.dart';
import '../../qr_scanner/domain/payment_qr.dart';
import '../../qr_scanner/presentation/qr_result_screen.dart';
import '../../qr_scanner/presentation/qr_scanner_screen.dart';
import '../data/billing_repository.dart';
import '../data/property_repository.dart';
import '../domain/bill_summary.dart';
import 'payment_history_screen.dart';
import 'utility_details_screen.dart';
import 'widgets/payment_tile.dart';
import 'widgets/property_dialog.dart';
import 'widgets/utility_account_dialog.dart';
import 'widgets/utility_card.dart';

class HomeHubScreen extends StatefulWidget {
  const HomeHubScreen({
    super.key,
    required this.accounts,
    required this.onOpenAccounts,
  });

  final AccountsController accounts;
  final VoidCallback onOpenAccounts;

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
    _loadProperties();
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

  Future<void> _scanReceipt() async {
    final navigator = Navigator.of(context);
    final raw = await navigator.push(
      MaterialPageRoute<String>(builder: (_) => const QrScannerScreen()),
    );
    if (raw == null) return;
    try {
      final accounts = await _repository.getAllUtilityAccounts();
      if (!mounted) return;
      final added = await navigator.push(
        MaterialPageRoute<bool>(
          builder: (_) =>
              QrResultScreen(qr: PaymentQr.parse(raw), accounts: accounts),
        ),
      );
      if (added != true) return;
      final bills = await _billing.getBills();
      if (!mounted) return;
      setState(() => _bills = bills);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Начисление добавлено')),
      );
    } catch (error) {
      _showError('Не удалось загрузить данные: $error');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final accountsByType = {
      for (final account in _accounts) account.type: account,
    };

    final payments = paymentHistory(_bills);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'OnoY',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Мой дом',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Счета и платежи — в одном месте',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _scanReceipt,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Сканировать квитанцию'),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Мои объекты',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: _addProperty,
                  icon: const Icon(Icons.add_home_work_outlined),
                  label: const Text('Добавить объект'),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
            else if (_properties.isEmpty)
              const InfoCard(
                icon: Icons.home_work_outlined,
                title: 'Добавьте первый объект',
                message:
                    'Создайте карточку жилья, чтобы сохранять привязанные к нему коммунальные счета.',
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final property in _properties)
                    ChoiceChip(
                      label: Text(property.name),
                      selected: property.id == _selectedPropertyId,
                      onSelected: (_) => _selectProperty(property),
                    ),
                ],
              ),
              if (_selectedProperty case final property?) ...[
                if (property.address.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    property.address,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                  'Коммунальные услуги',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                if (_accountsError != null)
                  InlineError(
                    message:
                        'Не удалось загрузить лицевые счета: $_accountsError',
                    onRetry: () => _selectProperty(property),
                  )
                else if (_areAccountsLoading)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  for (final type in UtilityType.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: UtilityCard(
                        type: type,
                        account: accountsByType[type],
                        bills: [
                          for (final bill in _bills)
                            if (bill.accountId == accountsByType[type]?.id)
                              bill,
                        ],
                        onTap: () => switch (accountsByType[type]) {
                          final account? => _openUtility(account),
                          null => _connectUtility(type),
                        },
                      ),
                    ),
              ],
            ],
            if (_selectedProperty case final property?) ...[
              const SizedBox(height: 14),
              _TotalDueCard(
                property: property,
                bills: _bills,
                showAllProperties: _properties.length > 1,
              ),
            ],
            const SizedBox(height: 14),
            TotalBalanceCard(
              controller: widget.accounts,
              onTap: widget.onOpenAccounts,
            ),
            const SizedBox(height: 24),
            Text(
              'История платежей',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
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
            if (payments.length > _recentPaymentsCount)
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PaymentHistoryScreen(payments: payments),
                    ),
                  ),
                  child: Text('Все платежи (${payments.length})'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TotalDueCard extends StatelessWidget {
  const _TotalDueCard({
    required this.property,
    required this.bills,
    required this.showAllProperties,
  });

  final Property property;
  final List<Bill> bills;
  final bool showAllProperties;

  @override
  Widget build(BuildContext context) {
    final propertyBills = bills.where((b) => b.propertyId == property.id);
    final title = switch (statusOf(propertyBills)) {
      BillStatus.noBills => 'Нет начислений',
      BillStatus.due => formatMoney(totalDue(propertyBills)),
      BillStatus.paid => 'Всё оплачено',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: DefaultTextStyle(
        style: Theme.of(context)
            .textTheme
            .bodyMedium!
            .copyWith(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('К оплате · ${property.name}'),
            const SizedBox(height: 6),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              showAllProperties
                  ? 'По всем объектам: ${formatMoney(totalDue(bills))}'
                  : 'Откройте услугу, чтобы добавить сумму из квитанции',
            ),
          ],
        ),
      ),
    );
  }
}
