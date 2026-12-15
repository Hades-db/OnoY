class Property {
  const Property({
    required this.id,
    required this.name,
    required this.address,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String address;
  final DateTime createdAt;

  factory Property.fromMap(Map<String, Object?> map) {
    return Property(
      id: map['id'] as int,
      name: map['name'] as String,
      address: map['address'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
