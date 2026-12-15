import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/features/lock/data/biometric_auth.dart';
import 'package:onoy/features/lock/presentation/lock_controller.dart';
import 'package:onoy/features/lock/presentation/lock_screen.dart';
import 'package:onoy/features/lock/presentation/pin_flow_screen.dart';

import 'support/memory_secrets.dart';

class _FakeBiometrics implements BiometricAuth {
  bool available = true;
  bool succeeds = true;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate() async => succeeds;
}

class _BrokenSecrets extends MemorySecrets {
  @override
  Future<String?> read(String key) async => throw StateError('сбой Keystore');
}

void main() {
  late MemorySecrets secrets;
  late _FakeBiometrics biometrics;
  late DateTime now;
  late int erased;

  LockController create({MemorySecrets? store}) => LockController(
        secrets: store ?? secrets,
        biometrics: biometrics,
        eraseDatabase: () async => erased++,
        now: () => now,
      );

  setUp(() {
    secrets = MemorySecrets();
    biometrics = _FakeBiometrics();
    now = DateTime(2026, 12, 15, 12);
    erased = 0;
  });

  Future<LockController> withPin(String pin) async {
    final lock = create();
    await lock.load();
    await lock.setPin(pin);
    return lock;
  }

  test('первый запуск предлагает PIN-код один раз', () async {
    final lock = create();
    await lock.load();
    expect(lock.stage, LockStage.offerSetup);
    await lock.skipSetup();
    expect(lock.stage, LockStage.open);

    final restarted = create();
    await restarted.load();
    expect(restarted.stage, LockStage.open);
  });

  test('после перезапуска нужен PIN-код, открыто он не хранится', () async {
    await withPin('7391');
    expect(secrets.values.values.join(), isNot(contains('7391')));

    final lock = create();
    await lock.load();
    expect(lock.stage, LockStage.locked);
    expect(await lock.unlockWithPin('0000'), PinCheck.wrong);
    expect(lock.stage, LockStage.locked);
    expect(await lock.unlockWithPin('7391'), PinCheck.correct);
    expect(lock.stage, LockStage.open);
    expect(lock.attemptsLeft, 5);
  });

  test('после 5 ошибок — пауза, она переживает перезапуск и растёт', () async {
    await withPin('7391');
    var lock = create();
    await lock.load();
    for (var i = 0; i < 4; i++) {
      expect(await lock.unlockWithPin('0000'), PinCheck.wrong);
    }
    expect(await lock.unlockWithPin('0000'), PinCheck.blocked);

    lock = create();
    await lock.load();
    expect(lock.blockedFor, const Duration(seconds: 30));
    expect(await lock.unlockWithPin('7391'), PinCheck.blocked);
    expect(lock.stage, LockStage.locked);

    now = now.add(const Duration(seconds: 31));
    expect(await lock.unlockWithPin('0000'), PinCheck.blocked);
    expect(lock.blockedFor, const Duration(minutes: 1));

    for (var i = 0; i < 80; i++) {
      now = now.add(lock.blockedFor);
      await lock.unlockWithPin('0000');
    }
    expect(lock.blockedFor, const Duration(minutes: 15));

    now = now.add(const Duration(minutes: 15));
    expect(await lock.unlockWithPin('7391'), PinCheck.correct);
  });

  test('блокируется после 30 секунд в фоне, не раньше', () async {
    final lock = await withPin('7391');
    lock.onBackground();
    now = now.add(const Duration(seconds: 29));
    await lock.onForeground();
    expect(lock.stage, LockStage.open);

    lock.onBackground();
    now = now.add(const Duration(seconds: 30));
    await lock.onForeground();
    expect(lock.stage, LockStage.locked);
  });

  test('перевод часов назад тоже блокирует', () async {
    final lock = await withPin('7391');
    lock.onBackground();
    now = now.subtract(const Duration(hours: 1));
    await lock.onForeground();
    expect(lock.stage, LockStage.locked);
  });

  test('биометрия включается только после успешной проверки', () async {
    final lock = await withPin('7391');
    biometrics.succeeds = false;
    await lock.setBiometrics(enabled: true);
    expect(lock.biometricsEnabled, isFalse);
    biometrics.succeeds = true;
    await lock.setBiometrics(enabled: true);

    final restarted = create();
    await restarted.load();
    biometrics.succeeds = false;
    await restarted.unlockWithBiometrics();
    expect(restarted.stage, LockStage.locked);
    biometrics.succeeds = true;
    await restarted.unlockWithBiometrics();
    expect(restarted.stage, LockStage.open);

    await restarted.removePin();
    expect(restarted.hasPin, isFalse);
    expect(restarted.biometricsEnabled, isFalse);
  });

  test('сбой хранилища не открывает приложение', () async {
    final lock = create(store: _BrokenSecrets());
    await lock.load();
    expect(lock.stage, LockStage.failed);
  });

  test('сброс стирает базу и секреты', () async {
    final lock = await withPin('7391');
    await lock.eraseEverything();
    expect(erased, 1);
    expect(secrets.values, isEmpty);
    expect(lock.stage, LockStage.offerSetup);
    expect(lock.resetCount, 1);
  });

  testWidgets('несовпавшие PIN-коды не сохраняются', (tester) async {
    final lock = create();
    await lock.load();
    await tester.pumpWidget(
      MaterialApp(
        home: PinFlowScreen(controller: lock, flow: PinFlow.welcome),
      ),
    );
    Future<void> enter(String pin) async {
      for (final digit in pin.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    await enter('1234');
    expect(find.text('Повторите PIN-код'), findsOneWidget);
    await enter('1235');
    expect(find.textContaining('не совпали'), findsOneWidget);
    expect(lock.hasPin, isFalse);

    await enter('1234');
    await enter('1234');
    expect(lock.hasPin, isTrue);
    expect(lock.stage, LockStage.open);
  });

  testWidgets('«Назад» сворачивает приложение, а снятие блокировки — нет', (
    tester,
  ) async {
    var minimized = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') minimized++;
        return null;
      },
    );
    biometrics.available = false;
    final lock = await withPin('7391');
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Text('данные')),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => LockScreen(controller: lock)),
    );
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(minimized, 1);
    expect(find.text('Введите PIN-код'), findsOneWidget);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(minimized, 1);
    expect(find.text('данные'), findsOneWidget);
  });
}
