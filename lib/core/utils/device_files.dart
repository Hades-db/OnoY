import 'package:flutter/services.dart';

/// Системные окна «Сохранить как» и «Открыть файл».
/// Разрешения не нужны: приложение видит только выбранный файл.
class DeviceFiles {
  const DeviceFiles();

  static const _channel = MethodChannel('kg.onoy/files');

  /// false — пользователь сам закрыл окно.
  Future<bool> savePdf(String name, Uint8List bytes) =>
      _save('savePdf', name, bytes);

  /// false — пользователь сам закрыл окно.
  Future<bool> saveBackup(String name, Uint8List bytes) =>
      _save('saveBackup', name, bytes);

  /// null — пользователь сам закрыл окно.
  Future<Uint8List?> open() => _channel.invokeMethod<Uint8List>('open');

  Future<bool> _save(String method, String name, Uint8List bytes) async =>
      await _channel.invokeMethod<bool>(
        method,
        {'name': name, 'bytes': bytes},
      ) ==
      true;
}
