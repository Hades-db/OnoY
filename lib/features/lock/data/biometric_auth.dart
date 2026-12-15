import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Проверка отпечатка или лица. Интерфейс нужен, чтобы подменять её в тестах.
abstract interface class BiometricAuth {
  /// Есть ли датчик и добавлен ли хотя бы один отпечаток или лицо.
  Future<bool> isAvailable();

  Future<bool> authenticate();
}

class DeviceBiometricAuth implements BiometricAuth {
  final _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Подтвердите, что это вы',
        biometricOnly: true,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'Вход в OnoY',
            signInHint: '',
            cancelButton: 'Ввести PIN-код',
          ),
        ],
      );
    } on LocalAuthException {
      // Отмена, слишком много попыток, датчик недоступен: остаётся PIN-код.
      return false;
    }
  }
}
