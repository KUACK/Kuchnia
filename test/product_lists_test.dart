import 'package:flutter_test/flutter_test.dart';
import 'package:kuchnia/models/product_lists.dart';

typedef _Product = ({String id, String category, int? day});

void main() {
  final now = DateTime(2026, 12, 29, 21);
  DateTime? expiration(int? day) =>
      day == null ? null : DateTime(now.year, now.month, now.day + day);

  List<int?> preview(List<int?> days) =>
      homeProducts(days, now: now, expirationOf: expiration);

  test('Start: pokazuje wszystkie daty od dziś do szóstego dnia', () {
    expect(preview([7, 6, 9, 3, 0, 5, null, -1]), [0, 3, 5, 6]);
    expect(preview([2, 1, 0, 7]), [0, 1, 2]);
  });

  test('Start: uzupełnia tylko wolne miejsca najbliższymi datami', () {
    expect(preview([30, 2, 16, 15, 15]), [2, 15, 15]);
    expect(preview([7, 1, 10, 4]), [1, 4, 7]);
    expect(preview([120, 21, 12, 32]), [12, 21, 32]);
  });

  test('Start: pomija brak daty i minione terminy, nie powiela pozycji', () {
    expect(preview([null, -1, 2, 8]), [2, 8]);
    expect(preview([null, -1]), isEmpty);
    expect(preview([]), isEmpty);
  });

  Map<String, List<_Product>> groups(List<_Product> products) => pantryGroups(
    products,
    expirationOf: (p) => expiration(p.day),
    categoryOf: (p) => p.category,
    idOf: (p) => p.id,
  );

  test('Spiżarnia: kategorie i wiersze zależą od najbliższego terminu', () {
    final products = <_Product>[
      (id: 'ryż', category: 'Produkty suche', day: 50),
      (id: 'ser', category: 'Nabiał', day: 9),
      (id: 'mleko', category: 'Nabiał', day: 2),
      (id: 'indyk', category: 'Mięso i ryby', day: 4),
      (id: 'makaron', category: 'Produkty suche', day: 1),
    ];
    final ordered = groups(products);
    expect(ordered.keys, ['Produkty suche', 'Nabiał', 'Mięso i ryby']);
    expect(ordered['Nabiał']!.map((p) => p.id), ['mleko', 'ser']);
    expect(ordered['Produkty suche']!.map((p) => p.id), ['makaron', 'ryż']);

    products.removeLast();
    expect(groups(products).keys, ['Nabiał', 'Mięso i ryby', 'Produkty suche']);
  });

  test('Spiżarnia: brak daty na końcu, remisy według identyfikatora', () {
    final ordered = groups([
      (id: 'a', category: 'Inne', day: null),
      (id: 'b', category: 'Nabiał', day: null),
      (id: 'd', category: 'Nabiał', day: 2),
      (id: 'c', category: 'Nabiał', day: 2),
      (id: 'e', category: 'Pieczywo', day: -1),
    ]);
    expect(ordered.keys, ['Pieczywo', 'Nabiał', 'Inne']);
    expect(ordered['Nabiał']!.map((p) => p.id), ['c', 'd', 'b']);
  });
}
