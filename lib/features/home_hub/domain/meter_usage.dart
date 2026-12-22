import '../../../shared/models/meter_reading.dart';

typedef MeterUsage = ({MeterReading reading, double used});

/// Расход к каждому показанию, последние первыми; [readings] в том же порядке.
/// Первое показание и показание после замены счётчика расхода не дают.
List<MeterUsage> meterUsage(List<MeterReading> readings) => [
      for (var i = 0; i + 1 < readings.length; i++)
        if (readings[i].value >= readings[i + 1].value)
          (
            reading: readings[i],
            used: readings[i].value - readings[i + 1].value,
          ),
    ];
