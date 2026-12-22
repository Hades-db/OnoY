import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/features/home_hub/presentation/widgets/bill_dialog.dart';
import 'package:onoy/features/home_hub/presentation/widgets/reading_dialog.dart';
import 'package:onoy/features/home_hub/presentation/utility_account_form_screen.dart';
import 'package:onoy/shared/models/meter_reading.dart';
import 'package:onoy/shared/models/tariff.dart';
import 'package:onoy/shared/models/utility_account.dart';

void main() {
  testWidgets('форма изменения открывается с сохранёнными данными', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: UtilityAccountFormScreen(
          type: UtilityType.gas,
          account: UtilityAccount(
            id: 1,
            propertyId: 1,
            type: UtilityType.gas,
            provider: 'Газовая служба',
            accountNumber: '55501',
          ),
        ),
      ),
    );
    expect(find.text('Изменить: Газ'), findsOneWidget);
    expect(find.text('Газовая служба'), findsOneWidget);
    expect(find.text('55501'), findsOneWidget);
  });

  testWidgets('показание меньше предыдущего требует повторного нажатия', (
    tester,
  ) async {
    ReadingDraft? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<ReadingDraft>(
              context: context,
              builder: (_) => ReadingDialog(
                unit: 'м³',
                readings: [
                  MeterReading(
                    id: 1,
                    value: 100,
                    takenAt: DateTime(2026, 11),
                  ),
                ],
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '5');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.textContaining('Меньше предыдущего'), findsOneWidget);

    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(result!.value, 5);
  });

  testWidgets('форма света подставляет тариф и собирает черновик', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4000);
    addTearDown(tester.view.reset);
    UtilityAccountDraft? draft;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => draft = await Navigator.of(context).push(
              MaterialPageRoute<UtilityAccountDraft>(
                builder: (_) => const UtilityAccountFormScreen(
                  type: UtilityType.electricity,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.text('Укажите поставщика'), findsOneWidget);

    Finder field(String label) => find.widgetWithText(TextFormField, label);
    await tester.enterText(field('Поставщик'), 'Электросеть');
    await tester.enterText(field('Лицевой счёт'), '12345');
    await tester.tap(find.text('Для населения с 1 мая 2026'));
    await tester.enterText(field('Цена сверх лимита (необязательно)'), '');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.text('Введите цену сверх лимита'), findsOneWidget);

    await tester.enterText(field('Цена сверх лимита (необязательно)'), '2,94');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    final tariff = draft!.tariff!;
    expect(
      (tariff.price, tariff.limit, tariff.overPrice),
      (
        Tariff.electricity2026.price,
        Tariff.electricity2026.limit,
        Tariff.electricity2026.overPrice,
      ),
    );
    expect(draft!.fixedAmount, isNull);
  });

  testWidgets('налог можно сохранить без номера, а своей услуге нужно имя', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: UtilityAccountFormScreen(type: UtilityType.other),
      ),
    );
    await tester.ensureVisible(find.text('Сохранить'));
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.text('Введите название'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: UtilityAccountFormScreen(
          key: ValueKey('tax'),
          type: UtilityType.landTax,
        ),
      ),
    );
    expect(find.text('Есть счётчик'), findsNothing);
    expect(find.text('Сумма в месяц (необязательно)'), findsNothing);
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Введите'), findsNothing);
  });

  testWidgets('у налога на жильё срок 1 сентября выбранного года', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BillDialog(
          type: UtilityType.propertyTax,
          initialPeriod: DateTime(2025),
        ),
      ),
    );
    expect(find.text('2025 год'), findsOneWidget);
    expect(find.text('01.09.2025'), findsOneWidget);
    await tester.tap(find.byTooltip('Убрать срок'));
    await tester.pumpAndSettle();
    expect(find.text('01.09.2025'), findsNothing);
  });
}
