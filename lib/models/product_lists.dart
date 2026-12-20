const homePreviewSize = 3;

/// Include all dates in the configured window, then fill any vacant
/// preview slots with the next dated products.
List<T> homeProducts<T>(
  Iterable<T> products, {
  required DateTime now,
  int windowDays = 7,
  int minimum = homePreviewSize,
  required DateTime? Function(T) expirationOf,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final cutoff = DateTime(now.year, now.month, now.day + windowDays);
  final dated = <({T product, DateTime date})>[];
  for (final product in products) {
    final date = expirationOf(product);
    if (date != null && !date.isBefore(today)) {
      dated.add((product: product, date: date));
    }
  }
  dated.sort((a, b) => a.date.compareTo(b.date));
  return [
    for (final (index, item) in dated.indexed)
      if (index < minimum || item.date.isBefore(cutoff)) item.product,
  ];
}

/// Insertion order puts the category with the earliest date first and
/// preserves the same date order inside each category.
Map<String, List<T>> pantryGroups<T>(
  Iterable<T> products, {
  required DateTime? Function(T) expirationOf,
  required String Function(T) categoryOf,
  required String Function(T) idOf,
}) {
  final dated = [
    for (final product in products)
      (product: product, date: expirationOf(product)),
  ];
  dated.sort((a, b) {
    final left = a.date;
    final right = b.date;
    if (left == null && right != null) return 1;
    if (left != null && right == null) return -1;
    if (left != null && right != null) {
      final comparison = left.compareTo(right);
      if (comparison != 0) return comparison;
    }
    return idOf(a.product).compareTo(idOf(b.product));
  });

  final groups = <String, List<T>>{};
  for (final item in dated) {
    final category = categoryOf(item.product);
    (groups[category] ??= <T>[]).add(item.product);
  }
  return groups;
}
