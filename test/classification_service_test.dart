import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_expense_ai/services/classification_service.dart';

import 'package:path/path.dart';


void main() {
  // Utiliser SQLite sur le PC pendant les tests.
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final service = ClassificationService();

  final cases = <String, String>{
    'Taxi vers ENIAD': 'Transport',
    'Achat au restaurant': 'Alimentation',
    'Livre Python': 'Études',
    'Billet de cinéma': 'Loisirs',
    'Achat de pharmacie': 'Santé',
    'Achat divers': 'Autres',
  };

  cases.forEach((description, expectedCategory) {
    test('"$description" -> $expectedCategory', () async {
      final result = await service.classify(description);

      expect(result, isNotNull);
      expect(result!.nomCategorie, expectedCategory);

      // Affichage utile pendant le développement.
      // ignore: avoid_print
      print('$description -> ${result.nomCategorie} '
          '(mot-clé : ${result.motCle ?? "aucun"})');
    });
  });

  test('description vide -> null', () async {
    expect(await service.classify('   '), isNull);
  });

  test('"business" ne déclenche pas "bus"', () async {
    final result = await service.classify('Business plan');
    expect(result?.motCle, isNot('bus'));
  });

setUpAll(() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // Supprimer l'ancienne base de test avant la première ouverture.
  await databaseFactory.deleteDatabase(
    join(await getDatabasesPath(), 'smart_expense.db'),
  );
});

}