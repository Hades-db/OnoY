import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Понятная пользователю причина, по которой копию нельзя прочитать.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

// Файл: метка, версия формата, соль, одноразовое число, шифротекст с печатью.
const _magic = [0x4F, 0x6E, 0x6F, 0x59]; // «OnoY»
const _formatVersion = 1;
const _saltLength = 16;
const _nonceLength = 12;
const _tagLength = 16;
const _headerLength = 4 + 1 + _saltLength + _nonceLength;

/// Проверяет, что это файл OnoY, ещё до ввода пароля.
void checkBackupFile(Uint8List file) {
  for (var i = 0; i < _magic.length; i++) {
    if (i >= file.length || file[i] != _magic[i]) {
      throw const BackupException('Это не резервная копия OnoY');
    }
  }
  if (file.length < _headerLength + _tagLength) {
    throw const BackupException('Файл повреждён: он сохранился не полностью');
  }
  if (file[_magic.length] != _formatVersion) {
    throw const BackupException(
      'Копия сделана в более новой версии OnoY. Обновите приложение.',
    );
  }
}

/// Шифрует [content] ключом, полученным из пароля. Занимает заметное время,
/// поэтому вызывать нужно в отдельном изоляте.
Uint8List encryptBackup(String content, String password) {
  final random = Random.secure();
  final header = Uint8List.fromList([
    ..._magic,
    _formatVersion,
    for (var i = 0; i < _saltLength + _nonceLength; i++) random.nextInt(256),
  ]);
  final sealed =
      _cipher(header, password, encrypt: true).process(utf8.encode(content));
  return Uint8List.fromList([...header, ...sealed]);
}

/// Обратное действие к [encryptBackup]; тоже только в отдельном изоляте.
String decryptBackup(Uint8List file, String password) {
  checkBackupFile(file);
  final header = Uint8List.sublistView(file, 0, _headerLength);
  try {
    return utf8.decode(
      _cipher(header, password, encrypt: false)
          .process(Uint8List.sublistView(file, _headerLength)),
    );
  } on InvalidCipherTextException {
    // Печать не сходится и при неверном пароле, и при порче файла:
    // различить эти случаи нельзя.
    throw const BackupException('Неверный пароль или файл повреждён');
  }
}

GCMBlockCipher _cipher(
  Uint8List header,
  String password, {
  required bool encrypt,
}) {
  final salt = Uint8List.sublistView(
    header,
    _headerLength - _nonceLength - _saltLength,
    _headerLength - _nonceLength,
  );
  final nonce = Uint8List.sublistView(header, _headerLength - _nonceLength);
  return GCMBlockCipher(AESEngine())
    ..init(
      encrypt,
      AEADParameters(
        KeyParameter(deriveKey(utf8.encode(password), salt)),
        _tagLength * 8,
        nonce,
        header,
      ),
    );
}

/// Argon2id: файл может попасть в чужие руки, и каждая попытка подобрать
/// пароль должна стоить времени и памяти. Менять числа можно только вместе
/// с версией формата, иначе старые копии перестанут открываться.
Uint8List deriveKey(
  Uint8List password,
  Uint8List salt, {
  int memoryKiB = 64 * 1024,
  int iterations = 3,
}) =>
    (Argon2BytesGenerator()
          ..init(
            Argon2Parameters(
              Argon2Parameters.ARGON2_id,
              salt,
              desiredKeyLength: 32,
              version: Argon2Parameters.ARGON2_VERSION_13,
              iterations: iterations,
              memory: memoryKiB,
              lanes: 1,
            ),
          ))
        .process(password);
