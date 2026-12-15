import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/features/accounts/domain/brand_colors.dart';
import 'package:onoy/features/accounts/presentation/widgets/bank_card.dart';
import 'package:onoy/shared/models/currency.dart';
import 'package:onoy/shared/models/money_account.dart';

MoneyAccount _card({
  String name = 'Зарплатная',
  CardNetwork network = CardNetwork.visa,
  bool isCredit = false,
  int balance = 6840000,
  String? tail = '8821',
}) =>
    MoneyAccount(
      id: 1,
      kind: MoneyAccountKind.card,
      name: name,
      currency: Currency.kgs,
      balance: balance,
      updatedAt: DateTime(2026, 12, 15),
      network: network,
      isCredit: isCredit,
      numberTail: tail,
    );

void main() {
  test('цвет берётся по банку, а без него — по платёжной системе', () {
    final green = brandByName('MBank');
    expect(green, isNotNull);
    expect(brandByName(' мбанк зарплатная'), green);
    expect(brandByName('О!Деньги'), isNot(green));
    expect(brandByName('Моя карта'), isNull);

    final visa = cardGradient(_card());
    expect(cardGradient(_card(name: 'Оптима')), isNot(visa));
    expect(cardGradient(_card(network: CardNetwork.elcart)), isNot(visa));
  });

  test('белый текст читается на карте любого цвета', () {
    final gradients = [
      for (final name in [
        'MBank',
        'Optima',
        'Айыл',
        'Бакай',
        'Demir',
        'О!',
        'Элсом',
      ])
        brandByName(name)!,
      for (final network in CardNetwork.values)
        cardGradient(_card(network: network)),
    ];
    for (final (start, end) in gradients) {
      for (final color in [start, end]) {
        final contrast = 1.05 / (color.computeLuminance() + 0.05);
        expect(contrast, greaterThanOrEqualTo(4.5), reason: '$color');
      }
    }
  });

  testWidgets('карта показывает долг, номер и копирование', (tester) async {
    var copied = 0;
    Future<void> show(MoneyAccount account) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BankCard(
                account: account,
                onTap: () {},
                onCopy: () => copied++,
              ),
            ),
          ),
        );

    await show(_card());
    expect(find.text('Зарплатная • Дебетовая'), findsOneWidget);
    expect(find.text('68 400 сом'), findsOneWidget);
    expect(find.text('•••• •••• •••• 8821'), findsOneWidget);
    await tester.tap(find.text('Копировать'));
    expect(copied, 1);

    await show(_card(isCredit: true, balance: -500000, tail: null));
    expect(find.text('Долг 5 000 сом'), findsOneWidget);
    expect(find.text('Копировать'), findsNothing);

    await show(_card(isCredit: true, balance: 0));
    expect(find.text('Долга нет'), findsOneWidget);
  });
}
