import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuchnia/models/kitchen_preferences.dart';
import 'package:kuchnia/services/local_reminders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Android dostaje jedno podsumowanie i polecenie skasowania planu',
    () async {
      const channel = MethodChannel('kuchnia/reminders');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final now = DateTime.now();
      final expiry = DateTime(now.year, now.month, now.day + 2);
      final products = [
        for (int i = 0; i < 10; i++)
          (name: 'Produkt $i', category: 'Nabiał', date: expiry),
      ];
      await LocalReminders.schedule(
        'ala/dom',
        products,
        const KitchenPreferences(reminders: true, minutes: 480),
      );
      final call = calls.single;
      expect(call.method, 'schedule');
      final plan = jsonDecode(call.arguments as String);
      expect(plan['account'], 'ala/dom');
      expect(plan['minutes'], 480);
      final group = (plan['groups'] as Map).values.single;
      expect(group['count'], 10);
      expect(group['lines'], hasLength(6));
      expect(group['lines'][0], 'Produkt 0 · jutro');
      await LocalReminders.schedule(
        'ala/dom',
        products,
        const KitchenPreferences(),
      );
      expect(calls.last.method, 'clear');
    },
  );
}
