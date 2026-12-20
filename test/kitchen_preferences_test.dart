import 'package:flutter_test/flutter_test.dart';
import 'package:kuchnia/models/kitchen_preferences.dart';
import 'package:kuchnia/models/product_lists.dart';
import 'package:kuchnia/models/shopping_activity.dart';

void main() {
  test(
    'Kolor pozostaje między alarmami, ostrzeżenia nie obejmują dat minionych i pustych',
    () {
      const prefs = KitchenPreferences();
      expect(prefs.isSoon('Produkty suche', 31), isFalse);
      for (final n in [30, 15, 3, 0]) {
        expect(prefs.isSoon('Produkty suche', n), isTrue);
      }
      expect(prefs.isSoon('Nabiał', 8), isFalse);
      expect(prefs.isSoon('Nabiał', 7), isTrue);
      expect(prefs.isSoon('Nabiał', -1), isFalse);
      expect(prefs.isSoon('Inne', null), isFalse);
    },
  );

  test('Progi dla dwóch osób są niezależne, wyciszenie nie usuwa koloru', () {
    final prefs = KitchenPreferences.fromData({
      'days': {
        'Nabiał': [2, 0, 5, 2, null, -2, 366],
        'Inne': [],
      },
      'muted': ['Nabiał'],
      'minutes': 1500,
      'reminders': true,
    });
    expect(prefs.minutes, 540);
    expect(prefs.offsets('Nabiał'), [5, 2, 0]);
    expect(prefs.offsets('Inne'), [3, 1]);
    expect(prefs.isSoon('Nabiał', 6), isFalse);
    expect(prefs.isSoon('Nabiał', 5), isTrue);
    expect(const KitchenPreferences().isSoon('Nabiał', 6), isTrue);
    expect(
      reminderPlan(
        [(name: 'Mleko', category: 'Nabiał', date: DateTime(2026, 1, 6))],
        prefs,
        DateTime(2026),
      ),
      isEmpty,
    );
  });

  test(
    'Jeden plan dzienny uwzględnia wyłącznie zaznaczone dni i nie powiela dat',
    () {
      final now = DateTime(2026, 12, 30, 8);
      final items = [
        (name: 'Ser', category: 'Nabiał', date: DateTime(2027, 1, 2)),
        (name: 'Ryż', category: 'Produkty suche', date: DateTime(2027, 1, 29)),
        (name: 'Po terminie', category: 'Nabiał', date: DateTime(2026, 12, 10)),
      ];
      expect(reminderPlan(items, const KitchenPreferences(), now), isEmpty);
      final plan = reminderPlan(
        items,
        const KitchenPreferences(reminders: true),
        now,
      );
      expect(plan, {
        20261230: ['Ser · za 3 dni', 'Ryż · za 30 dni'],
        20270101: ['Ser · jutro'],
        20270126: ['Ryż · za 3 dni'],
      });
      final updated = KitchenPreferences.fromData({
        'reminders': true,
        'days': {
          'Nabiał': [0],
        },
      });
      expect(reminderPlan(items.take(1), updated, now), {
        20270102: ['Ser · dzisiaj'],
      });
    },
  );

  test('Ustawienia zmieniają okno i uzupełnianie listy na Start', () {
    final now = DateTime(2026, 1, 1);
    List<int> preview(int window, int min) => homeProducts(
      [9, 7, 5, 14, 12, 1, 4, 0],
      now: now,
      windowDays: window,
      minimum: min,
      expirationOf: (offset) => DateTime(2026, 1, 1 + offset),
    );
    expect(preview(3, 4), [0, 1, 4, 5]);
    expect(preview(14, 3), [0, 1, 4, 5, 7, 9, 12]);
  });

  test(
    'Zakupy grupują się według autora i dwóch minut, bez własnych wpisów',
    () {
      ShoppingAddition entry(String who, int seconds, String name) =>
          (actor: who, name: name, at: DateTime(2026, 1, 1, 12, 0, seconds));
      final groups = shoppingGroups([
        entry('ja', 140, 'Woda'),
        entry('ala', 1, 'Sól'),
        entry('ala', 130, 'Mleko'),
        entry('ola', 115, 'Ser'),
        entry('ala', 10, 'Chleb'),
      ], 'ja');
      expect(groups.map((group) => group.map((item) => item.name)), [
        ['Mleko', 'Chleb'],
        ['Ser'],
        ['Sól'],
      ]);
    },
  );
}
