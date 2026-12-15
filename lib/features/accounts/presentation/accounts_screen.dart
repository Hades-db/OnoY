import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/sensitive_clipboard.dart';
import '../../../shared/models/money_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/inline_error.dart';
import 'accounts_controller.dart';
import 'money_account_form_screen.dart';
import 'widgets/money_account_tile.dart';
import 'widgets/total_balance_card.dart';

enum _AccountAction { copy, edit, delete }

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key, required this.controller});

  final AccountsController controller;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  static const _sections = {
    'Банковские карты': {MoneyAccountKind.card},
    'Кошельки и счета': {MoneyAccountKind.wallet, MoneyAccountKind.savings},
    'Криптовалюта': {MoneyAccountKind.crypto},
  };

  AccountsController get _controller => widget.controller;

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _add() async {
    final kind = await showModalBottomSheet<MoneyAccountKind>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final kind in MoneyAccountKind.values)
              ListTile(
                leading: Icon(switch (kind) {
                  MoneyAccountKind.card => Icons.credit_card,
                  MoneyAccountKind.wallet =>
                    Icons.account_balance_wallet_outlined,
                  MoneyAccountKind.savings => Icons.savings_outlined,
                  MoneyAccountKind.crypto => Icons.currency_bitcoin,
                }),
                title: Text(kind.label),
                onTap: () => Navigator.of(context).pop(kind),
              ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MoneyAccountFormScreen(kind: kind, onSave: _controller.add),
      ),
    );
  }

  Future<void> _copyNumber(MoneyAccount account) async {
    try {
      final number = await _controller.readNumber(account.id);
      if (number == null) {
        _showMessage('Номер не найден. Введите его заново в «Изменить».');
        return;
      }
      await copySensitive(number);
      _showMessage('Номер скопирован');
    } catch (error) {
      _showMessage('Не удалось скопировать номер: $error');
    }
  }

  Future<void> _edit(MoneyAccount account) async {
    final String number;
    try {
      number = await _controller.readNumber(account.id) ?? '';
    } catch (error) {
      // Открыть форму без номера нельзя: сохранение стёрло бы его.
      _showMessage('Не удалось прочитать номер: $error');
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MoneyAccountFormScreen(
          kind: account.kind,
          account: account,
          number: number,
          onSave: (draft) => _controller.update(account.id, draft),
        ),
      ),
    );
  }

  Future<void> _delete(MoneyAccount account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Удалить «${account.name}»?'),
        content: const Text(
          'Запись и номер исчезнут из OnoY. На сам счёт это не повлияет.',
        ),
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
    if (confirmed != true) return;
    try {
      await _controller.delete(account.id);
    } catch (error) {
      _showMessage('Не удалось удалить счёт: $error');
    }
  }

  Future<void> _openActions(MoneyAccount account) async {
    final action = await showModalBottomSheet<_AccountAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(account.name),
              subtitle: Text('Баланс от ${formatDate(account.updatedAt)}'),
            ),
            if (account.numberTail != null)
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: const Text('Скопировать номер'),
                onTap: () => Navigator.of(context).pop(_AccountAction.copy),
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Изменить баланс или данные'),
              onTap: () => Navigator.of(context).pop(_AccountAction.edit),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Удалить'),
              onTap: () => Navigator.of(context).pop(_AccountAction.delete),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    await switch (action) {
      _AccountAction.copy => _copyNumber(account),
      _AccountAction.edit => _edit(account),
      _AccountAction.delete => _delete(account),
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          children: [
            Text(
              'Счета',
              style: textTheme.headlineMedium?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            TotalBalanceCard(controller: _controller),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _add,
              icon: const Icon(Icons.add_card_outlined),
              label: const Text('Добавить счёт или карту'),
            ),
            if (_controller.isLoading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_controller.error case final error?) ...[
              const SizedBox(height: 20),
              InlineError(
                message: 'Не удалось загрузить счета: $error',
                onRetry: _controller.load,
              ),
            ] else if (_controller.accounts.isEmpty) ...[
              const SizedBox(height: 20),
              const InfoCard(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Счетов пока нет',
                message: 'Добавьте карты, кошельки и вклады, чтобы видеть все '
                    'деньги сразу. Балансы пока вводятся вручную.',
              ),
            ] else
              for (final MapEntry(key: title, value: kinds)
                  in _sections.entries)
                ..._section(
                  title,
                  _controller.accounts
                      .where((account) => kinds.contains(account.kind))
                      .toList(),
                  textTheme,
                ),
          ],
        ),
      ),
    );
  }

  List<Widget> _section(
    String title,
    List<MoneyAccount> accounts,
    TextTheme textTheme,
  ) {
    if (accounts.isEmpty) return const [];
    return [
      const SizedBox(height: 24),
      Text(
        title,
        style: textTheme.titleMedium?.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      for (final account in accounts) ...[
        const SizedBox(height: 12),
        MoneyAccountTile(
          account: account,
          onTap: () => _openActions(account),
          onCopy: () => _copyNumber(account),
        ),
      ],
    ];
  }
}
