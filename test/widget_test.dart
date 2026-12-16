
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:smart_expense_ai/main.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('SmartExpenseApp launches', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartExpenseApp());

    // Laisse le premier cycle de rendu et les opérations asynchrones avancer.
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(SmartExpenseApp), findsOneWidget);
  });
}
