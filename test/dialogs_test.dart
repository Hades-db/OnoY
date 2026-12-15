import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/features/home_hub/presentation/widgets/reading_dialog.dart';
import 'package:onoy/features/home_hub/presentation/widgets/utility_account_dialog.dart';
import 'package:onoy/shared/models/utility_account.dart';

void main() {
  testWidgets('форма изменения открывается с сохранёнными данными', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: UtilityAccountDialog(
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
    double? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<double>(
              context: context,
              builder: (_) => const ReadingDialog(unit: 'м³', previous: 100),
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
    expect(result, 5);
  });
}
