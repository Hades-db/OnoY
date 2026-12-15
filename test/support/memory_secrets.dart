import 'package:onoy/core/utils/secret_store.dart';

class MemorySecrets implements SecretStore {
  final values = <String, String>{};
  bool failOnWrite = false;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    if (failOnWrite) throw StateError('хранилище недоступно');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> deleteAll() async => values.clear();
}
