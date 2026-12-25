import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/sensitive_clipboard.dart';
import '../../../shared/models/money_account.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/inline_error.dart';
import '../../../shared/widgets/section_title.dart';
import 'accounts_controller.dart';
import 'money_account_form_screen.dart';
import 'widgets/account_list_card.dart';
import 'widgets/bank_card.dart';

enum _AccountAction { copy, edit, delete }

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key, required this.controller});

  final AccountsController controller;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  /// Списки под картами, каждый в своей карточке.
  static const _lists = {
    MoneyAccountKind.wallet: 'Электронные кошельки',
    MoneyAccountKind.savings: 'Счета и вклады',
    MoneyAccountKind.crypto: 'Криптокошельки',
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
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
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
    if (kind != null && mounted) await _openForm(kind);
  }

  Future<void> _openForm(MoneyAccountKind kind) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              MoneyAccountFormScreen(kind: kind, onSave: _controller.add),
        ),
      );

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
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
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
    return SafeArea(
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            if (_controller.isLoading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_controller.error case final error?)
              InlineError(
                message: 'Не удалось загрузить счета: $error',
                onRetry: _controller.load,
              )
            else ...[
              if (_controller.accounts.isEmpty) ...[
                const InfoCard(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Счетов пока нет',
                  message: 'Добавьте карты, кошельки и вклады, чтобы видеть '
                      'все деньги сразу. Балансы пока вводятся вручную.',
                ),
                const SizedBox(height: 12),
              ] else
                ..._content(),
              FilledButton.icon(
                onPressed: _add,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Добавить счёт или карту'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _content() {
    List<MoneyAccount> ofKind(MoneyAccountKind kind) => [
          for (final account in _controller.accounts)
            if (account.kind == kind) account,
        ];

    return [
      SectionTitle(
        'Банковские карты',
        trailing: TextButton(
          onPressed: () => _openForm(MoneyAccountKind.card),
          child: const Text('+ Добавить'),
        ),
      ),
      const SizedBox(height: 4),
      for (final card in ofKind(MoneyAccountKind.card)) ...[
        BankCard(
          account: card,
          onTap: () => _openActions(card),
          onCopy: () => _copyNumber(card),
        ),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 2),
      for (final MapEntry(key: kind, value: title) in _lists.entries)
        if (ofKind(kind) case final accounts when accounts.isNotEmpty) ...[
          AccountListCard(
            title: title,
            accounts: accounts,
            onTap: _openActions,
          ),
          const SizedBox(height: 12),
        ],
    ];
  }
}
