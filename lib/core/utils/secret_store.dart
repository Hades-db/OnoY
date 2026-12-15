import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Хранилище чувствительных строк. Интерфейс нужен, чтобы подменять его в тестах.
abstract interface class SecretStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);

  Future<void> deleteAll();
}

/// Шифрует значения ключом из системного хранилища (Android Keystore).
class SecureSecretStore implements SecretStore {
  const SecureSecretStore();

  // По умолчанию плагин при ошибке чтения молча стирает всё: пропали бы и
  // номера, и PIN-код, а приложение открылось бы без защиты.
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}
