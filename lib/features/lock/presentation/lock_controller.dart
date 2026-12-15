import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/secret_store.dart';
import '../data/biometric_auth.dart';

enum LockStage {
  loading,

  /// Настройки входа не читаются. Данные при этом не показываем.
  failed,

  /// Первый запуск: предлагаем придумать PIN-код.
  offerSetup,
  locked,
  open,
}

enum PinCheck { correct, wrong, blocked }

/// Вход в приложение: PIN-код, биометрия и повторная блокировка.
class LockController extends ChangeNotifier {
  LockController({
    SecretStore secrets = const SecureSecretStore(),
    BiometricAuth? biometrics,
    Future<void> Function()? eraseDatabase,
    DateTime Function() now = DateTime.now,
  })  : _secrets = secrets,
        _biometrics = biometrics ?? DeviceBiometricAuth(),
        _eraseDatabase = eraseDatabase ?? AppDatabase.instance.erase,
        _now = now;

  static const pinLength = 4;

  /// Столько можно пробыть в другом приложении, не вводя PIN-код заново:
  /// например, чтобы вставить скопированный номер.
  static const gracePeriod = Duration(seconds: 30);

  static const _freeAttempts = 5;
  static const _firstBlock = Duration(seconds: 30);
  static const _maxBlock = Duration(minutes: 15);

  static const _pinKey = 'lock_pin';
  static const _failuresKey = 'lock_failures';
  static const _biometricsKey = 'lock_biometrics';
  static const _offerSeenKey = 'lock_offer_seen';

  final SecretStore _secrets;
  final BiometricAuth _biometrics;
  final Future<void> Function() _eraseDatabase;
  final DateTime Function() _now;

  LockStage stage = LockStage.loading;
  bool hasPin = false;
  bool biometricsEnabled = false;
  bool biometricsAvailable = false;

  /// Растёт после стирания данных, чтобы приложение построило экраны заново.
  int resetCount = 0;

  int _failures = 0;
  DateTime? _blockedUntil;
  DateTime? _leftAt;

  bool get canUseBiometrics => biometricsEnabled && biometricsAvailable;

  int get attemptsLeft => max(0, _freeAttempts - _failures);

  /// Сколько ещё нельзя вводить PIN-код.
  Duration get blockedFor {
    final left = _blockedUntil?.difference(_now()) ?? Duration.zero;
    if (left <= Duration.zero) return Duration.zero;
    // Если часы перевели назад, не ждём дольше самой длинной паузы.
    return left > _maxBlock ? _maxBlock : left;
  }

  Future<void> load() async {
    try {
      hasPin = await _secrets.read(_pinKey) != null;
      biometricsEnabled = await _secrets.read(_biometricsKey) != null;
      final failures = (await _secrets.read(_failuresKey))?.split('|');
      _failures = failures == null ? 0 : int.parse(failures[0]);
      _blockedUntil = failures == null ? null : DateTime.tryParse(failures[1]);
      biometricsAvailable = await _biometrics.isAvailable();
      final offerSeen = await _secrets.read(_offerSeenKey) != null;
      stage = hasPin
          ? LockStage.locked
          : offerSeen
              ? LockStage.open
              : LockStage.offerSetup;
    } catch (_) {
      stage = LockStage.failed;
    }
    notifyListeners();
  }

  Future<PinCheck> checkPin(String pin) async {
    if (blockedFor > Duration.zero) return PinCheck.blocked;
    final saved = (await _secrets.read(_pinKey))!.split(':');

    // Попытку записываем до сравнения: иначе счётчик можно обойти, закрывая
    // приложение сразу после ввода.
    final failures = _failures + 1;
    final extra = failures - _freeAttempts;
    final blockedUntil = extra < 0
        ? null
        : _now().add(
            extra >= 5
                ? _maxBlock
                : _min(_firstBlock * (1 << extra), _maxBlock),
          );
    await _secrets.write(
      _failuresKey,
      '$failures|${blockedUntil?.toIso8601String() ?? ''}',
    );

    if (_hash(pin, saved[0]) == saved[1]) {
      await _clearFailures();
      return PinCheck.correct;
    }
    _failures = failures;
    _blockedUntil = blockedUntil;
    notifyListeners();
    return blockedUntil == null ? PinCheck.wrong : PinCheck.blocked;
  }

  Future<PinCheck> unlockWithPin(String pin) async {
    final result = await checkPin(pin);
    if (result == PinCheck.correct) _open();
    return result;
  }

  Future<void> unlockWithBiometrics() async {
    if (!canUseBiometrics || !await _biometrics.authenticate()) return;
    await _clearFailures();
    _open();
  }

  Future<void> setPin(String pin) async {
    final random = Random.secure();
    final salt = base64Encode(List.generate(16, (_) => random.nextInt(256)));
    await _secrets.write(_pinKey, '$salt:${_hash(pin, salt)}');
    await _secrets.write(_offerSeenKey, '1');
    await _clearFailures();
    hasPin = true;
    _open();
  }

  Future<void> skipSetup() async {
    await _secrets.write(_offerSeenKey, '1');
    _open();
  }

  Future<void> removePin() async {
    await _secrets.delete(_biometricsKey);
    biometricsEnabled = false;
    await _secrets.delete(_pinKey);
    hasPin = false;
    notifyListeners();
  }

  /// Включить биометрию может только тот, кто её пройдёт.
  Future<void> setBiometrics({required bool enabled}) async {
    if (enabled) {
      if (!hasPin || !await _biometrics.authenticate()) return;
      await _secrets.write(_biometricsKey, '1');
    } else {
      await _secrets.delete(_biometricsKey);
    }
    biometricsEnabled = enabled;
    notifyListeners();
  }

  void onBackground() {
    // Пока экран заблокирован, отсчитывать нечего.
    if (stage == LockStage.open) _leftAt ??= _now();
  }

  Future<void> onForeground() async {
    final leftAt = _leftAt;
    _leftAt = null;
    if (leftAt != null && hasPin && stage == LockStage.open) {
      final away = _now().difference(leftAt);
      // Отрицательное время — часы перевели назад.
      if (away.isNegative || away >= gracePeriod) {
        stage = LockStage.locked;
        notifyListeners();
      }
    }
    // Отпечаток могли добавить или удалить в настройках телефона.
    final available = await _biometrics.isAvailable();
    if (available == biometricsAvailable) return;
    biometricsAvailable = available;
    notifyListeners();
  }

  /// Забытый PIN-код восстановить нельзя, можно только начать заново.
  Future<void> eraseEverything() async {
    // Секреты последними: пока база цела, вход остаётся закрытым.
    await _eraseDatabase();
    await _secrets.deleteAll();
    resetCount++;
    await load();
  }

  void _open() {
    stage = LockStage.open;
    notifyListeners();
  }

  Future<void> _clearFailures() async {
    await _secrets.delete(_failuresKey);
    _failures = 0;
    _blockedUntil = null;
  }

  static Duration _min(Duration a, Duration b) => a < b ? a : b;

  /// Четыре цифры легко перебрать при любом хеше, поэтому PIN-код защищают
  /// шифрование хранилища и лимит попыток, а хеш лишь не хранит его открыто.
  static String _hash(String pin, String salt) =>
      Hmac(sha256, base64Decode(salt)).convert(utf8.encode(pin)).toString();
}
