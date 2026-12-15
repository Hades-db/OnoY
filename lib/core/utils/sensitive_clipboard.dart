import 'package:flutter/services.dart';

const _channel = MethodChannel('kg.onoy/clipboard');

/// Копирует текст с пометкой «секретно»: Android 13+ не показывает его
/// во всплывающем окне. Обычный Clipboard так не умеет.
Future<void> copySensitive(String text) =>
    _channel.invokeMethod<void>('copySensitive', text);
