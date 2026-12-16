import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/database/database_helper.dart';
import 'package:smart_expense_ai/services/category_service.dart';
import 'package:smart_expense_ai/services/classification_service.dart';

void main() {
  final service = ClassificationService();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.resetForTest(dbPath: inMemoryDatabasePath);
    await CategoryService().initializeDefaultRules();
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.resetForTest();
  });

  final cases = <String, String>{
    'Taxi vers ENIAD': 'Transport',
    'Achat au restaurant': 'Alimentation',
    'Livre Python': 'Études',
    'Billet de cinéma': 'Loisirs',
    'Achat de pharmacie': 'Santé',
    'Paiement loyer mensuel': 'Logement',
    'Frais formation Dart': 'Études',
    'Achat divers': 'Autres',
  };

  cases.forEach((description, expectedCategory) {
    test('"$description" -> $expectedCategory', () async {
      final result = await service.classify(description);

      expect(result, isNotNull);
      expect(result!.nomCategorie, expectedCategory);
    });
  });

  test('description vide -> null', () async {
    expect(await service.classify('   '), isNull);
  });

  test('"business" ne déclenche pas "bus"', () async {
    final result = await service.classify('Business plan');
    expect(result?.motCle, isNot('bus'));
  });
}
