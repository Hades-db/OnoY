import 'package:flutter/foundation.dart';

import '../../../shared/models/money_account.dart';
import '../data/money_account_repository.dart';

/// Общее состояние счетов для вкладки «Счета» и баланса на главном экране.
class AccountsController extends ChangeNotifier {
  AccountsController({MoneyAccountRepository? repository})
      : _repository = repository ?? MoneyAccountRepository();

  final MoneyAccountRepository _repository;

  List<MoneyAccount> accounts = [];
  bool isLoading = true;
  String? error;

  Future<void> load() async {
    try {
      accounts = await _repository.getAccounts();
      error = null;
    } catch (exception) {
      error = exception.toString();
    }
    isLoading = false;
    notifyListeners();
  }

  Future<String?> readNumber(int accountId) =>
      _repository.readNumber(accountId);

  Future<void> add(MoneyAccountDraft draft) async {
    await _repository.add(draft);
    await load();
  }

  Future<void> update(int accountId, MoneyAccountDraft draft) async {
    await _repository.update(accountId, draft);
    await load();
  }

  Future<void> delete(int accountId) async {
    await _repository.delete(accountId);
    await load();
  }
}
