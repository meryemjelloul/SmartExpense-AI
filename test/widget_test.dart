import 'package:flutter_test/flutter_test.dart';
import 'package:smart_expense_ai/main.dart';

void main() {
  testWidgets('SmartExpenseApp launches', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartExpenseApp());

    expect(find.byType(SmartExpenseApp), findsOneWidget);
  });
}