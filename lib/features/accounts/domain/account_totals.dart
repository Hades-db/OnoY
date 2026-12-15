import '../../../shared/models/currency.dart';
import '../../../shared/models/money_account.dart';

/// Баланс по каждой валюте отдельно: без курсов складывать их нельзя.
/// Порядок валют — как в [Currency], поэтому сомы всегда первые.
Map<Currency, int> totalsByCurrency(Iterable<MoneyAccount> accounts) {
  final totals = <Currency, int>{};
  for (final account in accounts) {
    totals.update(
      account.currency,
      (total) => total + account.balance,
      ifAbsent: () => account.balance,
    );
  }
  return {
    for (final currency in Currency.values)
      if (totals[currency] case final total?) currency: total,
  };
}
