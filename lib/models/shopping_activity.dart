typedef ShoppingAddition = ({String name, String actor, DateTime at});

/// The newest addition starts a two-minute window for that member.
List<List<ShoppingAddition>> shoppingGroups(
  Iterable<ShoppingAddition> changes,
  String userId,
) {
  final items = changes.where((item) => item.actor != userId).toList()
    ..sort((a, b) => b.at.compareTo(a.at));
  final groups = <List<ShoppingAddition>>[];
  final latest = <String, List<ShoppingAddition>>{};
  for (final item in items) {
    final current = latest[item.actor];
    if (current == null ||
        current.first.at.difference(item.at) > const Duration(minutes: 2)) {
      final group = [item];
      latest[item.actor] = group;
      groups.add(group);
    } else {
      current.add(item);
    }
  }
  return groups;
}
