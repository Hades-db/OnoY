import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onoy/features/accounts/presentation/accounts_controller.dart';
import 'package:onoy/features/accounts/presentation/accounts_screen.dart';

void main() {
  testWidgets('в меню нового счёта доступны все пункты на низком экране', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(851, 393)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = AccountsController()..isLoading = false;
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AccountsScreen(controller: controller))),
    );
    final add = find.textContaining('Добавить счёт');
    await tester.ensureVisible(add.first);
    await tester.pumpAndSettle();
    await tester.tap(add.first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Криптокошелёк'),
      60,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Криптокошелёк').hitTestable(), findsOneWidget);
  });
}
