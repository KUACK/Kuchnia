const defaultReminderDays = <String, List<int>>{
  'Nabiał': [7, 3, 1],
  'Mięso i ryby': [3, 1],
  'Warzywa': [3, 1],
  'Owoce': [3, 1],
  'Pieczywo': [2, 1],
  'Produkty suche': [30, 3],
  'Napoje': [7, 3],
  'Inne': [3, 1],
};

final productCategories = List<String>.unmodifiable(defaultReminderDays.keys);

class KitchenPreferences {
  const KitchenPreferences({
    this.previewDays = 7,
    this.previewSize = 3,
    this.groupCategories = true,
    this.theme = 'system',
    this.reminders = false,
    this.minutes = 540,
    this.shopping = true,
    this.days = defaultReminderDays,
    this.muted = const {},
  });

  final int previewDays;
  final int previewSize;
  final bool groupCategories;
  final String theme;
  final bool reminders;
  final int minutes;
  final bool shopping;
  final Map<String, List<int>> days;
  final Set<String> muted;

  static const windows = [3, 5, 7, 14];
  static const sizes = [3, 4, 5];

  factory KitchenPreferences.fromData(Object? data) {
    if (data is! Map) return const KitchenPreferences();
    final selected = data['days'];
    final days = {...defaultReminderDays};
    for (final category in productCategories) {
      final values = selected is Map ? selected[category] : null;
      if (values is! List) continue;
      final valid = values
          .whereType<int>()
          .where((d) => d >= 0 && d <= 365)
          .toSet();
      if (valid.isNotEmpty) {
        days[category] = valid.toList()..sort((a, b) => b.compareTo(a));
      }
    }
    final minutes = data['minutes'];
    final muted = data['muted'];
    return KitchenPreferences(
      previewDays:
          data['previewDays'] is int && windows.contains(data['previewDays'])
          ? data['previewDays'] as int
          : 7,
      previewSize:
          data['previewSize'] is int && sizes.contains(data['previewSize'])
          ? data['previewSize'] as int
          : 3,
      groupCategories: data['groupCategories'] != false,
      theme: const ['dark', 'light'].contains(data['theme'])
          ? data['theme'] as String
          : 'system',
      reminders: data['reminders'] == true,
      minutes: minutes is int && minutes >= 0 && minutes < 1440 ? minutes : 540,
      shopping: data['shopping'] != false,
      days: days,
      muted: muted is List
          ? productCategories.where(muted.contains).toSet()
          : {},
    );
  }

  List<int> offsets(String category) => days[category] ?? days['Inne']!;

  // Silencing alerts does not change the visual warning window.
  bool isSoon(String category, int? remaining) =>
      remaining != null &&
      remaining >= 0 &&
      remaining <= offsets(category).first;
}

typedef ExpiryItem = ({String name, String category, DateTime date});

/// Local calendar days, including across changes of daylight saving time.
Map<int, List<String>> reminderPlan(
  Iterable<ExpiryItem> products,
  KitchenPreferences preferences,
  DateTime now,
) {
  final groups = <int, List<String>>{};
  if (!preferences.reminders) return groups;
  final today = DateTime(now.year, now.month, now.day);
  for (final product in products) {
    final category = preferences.days.containsKey(product.category)
        ? product.category
        : 'Inne';
    if (preferences.muted.contains(category)) continue;
    final date = product.date;
    for (final offset in preferences.offsets(category)) {
      final day = DateTime(date.year, date.month, date.day - offset);
      if (day.isBefore(today)) continue;
      final key = day.year * 10000 + day.month * 100 + day.day;
      final label = switch (offset) {
        0 => 'dzisiaj',
        1 => 'jutro',
        _ => 'za $offset dni',
      };
      (groups[key] ??= []).add('${product.name} · $label');
    }
  }
  return groups;
}
