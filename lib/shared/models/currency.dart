enum Currency {
  kgs('сом'),
  usd('USD'),
  eur('EUR'),
  rub('RUB'),
  kzt('KZT'),
  usdt('USDT', isCrypto: true),
  btc('BTC', isCrypto: true),
  eth('ETH', isCrypto: true);

  const Currency(this.label, {this.isCrypto = false});

  final String label;
  final bool isCrypto;

  /// Число знаков после запятой: баланс хранится целым в долях единицы.
  /// Для ETH хватает 8 знаков, а 18 не поместились бы в 64-битное число.
  int get decimals => isCrypto ? 8 : 2;
}
