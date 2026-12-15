class MeterReading {
  const MeterReading({
    required this.id,
    required this.value,
    required this.takenAt,
  });

  final int id;
  final double value;
  final DateTime takenAt;

  factory MeterReading.fromMap(Map<String, Object?> map) {
    return MeterReading(
      id: map['id'] as int,
      value: (map['value'] as num).toDouble(),
      takenAt: DateTime.parse(map['taken_at'] as String),
    );
  }
}
