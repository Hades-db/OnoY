import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/core/database/app_database.dart';
import 'package:onoy/core/theme/app_theme.dart';
import 'package:onoy/core/utils/formatters.dart';
import 'package:onoy/features/accounts/presentation/accounts_controller.dart';
import 'package:onoy/features/home_hub/data/billing_repository.dart';
import 'package:onoy/features/home_hub/data/property_repository.dart';
import 'package:onoy/features/home_hub/presentation/home_hub_screen.dart';
import 'package:onoy/shared/models/tariff.dart';
import 'package:onoy/shared/models/utility_account.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Путь человека по настоящим экранам и настоящей базе.
void main() {
  testWidgets('показание → начисление по тарифу → оплата → расходы', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // База работает в настоящем времени, а экран — в тестовом.
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await settle();
    }

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final directory = Directory.systemTemp.createTempSync('onoy_flow');
    final accounts = AccountsController();
    await tester.runAsync(() async {
      await databaseFactory.setDatabasesPath(directory.path);
      final properties = PropertyRepository();
      final home = await properties.addProperty(name: 'Дом', address: '');
      final light = await properties.addUtilityAccount(
        home,
        const UtilityAccountDraft(
          type: UtilityType.electricity,
          provider: 'Электросеть',
          accountNumber: '123456789',
          tariff: Tariff.electricity2026,
        ),
      );
      await BillingRepository().addReading(
        accountId: light,
        value: 1000,
        takenAt: DateTime.now().subtract(const Duration(days: 30)),
      );
      await accounts.load();
    });

    final changed = ValueNotifier(0);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: lightTheme,
        home: Scaffold(
          body: HomeHubScreen(
            accounts: accounts,
            onOpenAccounts: () {},
            billsChanged: changed,
          ),
        ),
      ),
    );
    await settle();
    expect(find.text('Налоги'), findsOneWidget);
    expect(find.text('Добавить налог'), findsOneWidget);

    await tap(find.text('Электричество'));
    await tap(find.text('Добавить').last);
    await tester.enterText(find.byType(TextFormField), '1800');
    await tap(find.text('Сохранить'));

    // 700 × 1,64 + 100 × 2,94
    expect(find.text('Новое начисление'), findsOneWidget);
    expect(find.text('1\u00A0442'), findsOneWidget);
    await tap(find.text('Сохранить'));
    await tap(find.byType(BackButton));

    await tap(find.text('К оплате: 1 начисление'));
    await tap(find.text('Отметить оплаченным'));
    expect(find.text('Всё оплачено'), findsOneWidget);
    await tap(find.byType(BackButton));

    await tap(find.text('Расходы в этом месяце'));
    expect(find.text('Оплачено за год'), findsOneWidget);
    expect(find.text(formatMoney(144200)), findsWidgets);
    await tap(find.byType(BackButton));

    // Удаление услуги возвращает на главный экран без неё.
    await tap(find.text('Электросеть · •••• 6789'));
    await tap(find.byTooltip('Удалить'));
    await tap(find.widgetWithText(FilledButton, 'Удалить'));
    expect(find.text('Электросеть · •••• 6789'), findsNothing);
    expect(find.text('Налоги'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(AppDatabase.instance.erase);
    accounts.dispose();
    changed.dispose();
  });
}
