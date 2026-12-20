import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/kitchen_preferences.dart';
import '../services/households.dart';

class KitchenScope extends InheritedWidget {
  const KitchenScope({
    super.key,
    required this.user,
    required this.profile,
    required this.house,
    required this.preferences,
    required super.child,
  });

  final User user;
  final Data profile;
  final Data house;
  final KitchenPreferences preferences;

  String get id => profile['householdId'] as String;
  Households get service => Households(user);
  bool get owner => house['ownerId'] == user.uid;
  List<String> get members =>
      (house['memberIds'] as List? ?? []).whereType<String>().toList();
  String get displayName =>
      (profile['displayName'] as String? ?? user.displayName ?? '').trim();
  String memberName(String uid) {
    final names = house['memberNames'];
    final name = uid == user.uid
        ? displayName
        : names is Map
        ? names[uid]
        : null;
    if (name is String && name.trim().isNotEmpty) return name;
    final index = members.indexOf(uid);
    return index < 0 ? 'Domownik' : 'Domownik ${index + 1}';
  }

  Future<void> save(String field, Object value) =>
      service.profile.update({'preferences.$field': value});

  static KitchenScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitchenScope>()!;

  @override
  bool updateShouldNotify(KitchenScope oldWidget) =>
      profile != oldWidget.profile ||
      house != oldWidget.house ||
      user != oldWidget.user;
}
