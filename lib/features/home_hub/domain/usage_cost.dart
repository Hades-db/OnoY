import '../../../shared/models/meter_reading.dart';
import '../../../shared/models/tariff.dart';

typedef UsageCost = ({double used, int amount, int months});

const _daysInMonth = 30.44;

/// Показания, снятые за столько дней, могут относиться к одному месяцу.
const _maxMonthDays = 35;

/// Стоимость расхода к показанию с номером [index]; [readings] — последние
/// первыми. null, если расход посчитать нельзя.
///
/// Лимит тарифа месячный. Если показаний не было несколько месяцев, он
/// умножается на их число, а если за месяц их несколько — учитывается, сколько
/// этого лимита уже израсходовано.
UsageCost? usageCost(Tariff tariff, List<MeterReading> readings, int index) {
  if (index < 0 || index + 1 >= readings.length) return null;
  final reading = readings[index];
  final used = reading.value - readings[index + 1].value;
  if (used < 0) return null;

  double daysSince(MeterReading other) =>
      reading.takenAt.difference(other.takenAt).inMinutes / (24 * 60);

  final months = (daysSince(readings[index + 1]) / _daysInMonth).round();
  if (months > 1) {
    return (
      used: used,
      amount: tariff.cost(used, months: months),
      months: months
    );
  }

  var before = 0.0;
  for (var i = index + 1; i + 1 < readings.length; i++) {
    final sameMonth = readings[i].takenAt.year == reading.takenAt.year &&
        readings[i].takenAt.month == reading.takenAt.month;
    final part = readings[i].value - readings[i + 1].value;
    if (!sameMonth || part < 0 || daysSince(readings[i + 1]) > _maxMonthDays) {
      break;
    }
    before += part;
  }
  return (
    used: used,
    amount: tariff.cost(before + used) - tariff.cost(before),
    months: 1,
  );
}
