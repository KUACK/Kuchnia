import 'package:flutter/material.dart';

import '../screens/pantry_screen.dart';
import '../screens/shopping_list_screen.dart';

void navigateToTab(
  BuildContext context, {
  required String householdId,
  required int from,
  required int to,
}) {
  if (to == from) return;

  if (to == 0) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    return;
  }

  final Widget? destination = switch (to) {
    1 => PantryScreen(householdId: householdId, showBackButton: false),
    2 => ShoppingListScreen(householdId: householdId),
    _ => null,
  };

  if (destination == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ta funkcja będzie dostępna później.')),
    );
    return;
  }

  final route = MaterialPageRoute<void>(builder: (_) => destination);

  if (from == 0) {
    Navigator.of(context).push(route);
  } else {
    Navigator.of(context).pushReplacement(route);
  }
}
