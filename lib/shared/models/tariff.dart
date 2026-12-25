import 'dart:math';

/// Цена единицы по счётчику. После [limit] единиц в месяц действует
/// [overPrice] — так устроен тариф на свет для населения.
class Tariff {
  const Tariff({required this.price, this.limit, this.overPrice})
      : assert((limit == null) == (overPrice == null));

  /// Сколько долей в одном соме: тарифы бывают точнее тыйына.
  static const scale = 10000;

  /// Свет для населения с 1 мая 2026 года. Меняется каждый год 1 мая, поэтому
  /// подставляется только по нажатию.
  static const electricity2026 = Tariff(
    price: 16400,
    limit: 700,
    overPrice: 29400,
  );

  /// В долях сома, см. [scale].
  final int price;
  final double? limit;
  final int? overPrice;

  /// Стоимость [used] единиц, израсходованных за [months] месяцев, в тыйынах.
  int cost(double used, {int months = 1}) {
    final limit = this.limit;
    final cheap = limit == null ? used : min(used, limit * months);
    final sum = cheap * price + (used - cheap) * (overPrice ?? price);
    return (sum / (scale / 100)).round();
  }
}
