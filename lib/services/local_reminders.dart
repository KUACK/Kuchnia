import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/kitchen_preferences.dart';

class LocalReminders {
  static const _channel = MethodChannel('kuchnia/reminders');
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> _invoke(String method, [Object? data]) async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>(method, data) ?? false;
    } on PlatformException catch (error) {
      debugPrint('Przypomnienia: ${error.code}');
    } on MissingPluginException {
      debugPrint('Brak obsługi przypomnień na urządzeniu.');
    }
    return false;
  }

  static Future<bool> allowed() => _invoke('allowed');
  static Future<bool> request() => _invoke('request');
  static Future<bool> settings() => _invoke('settings');
  static Future<bool> clear() => _invoke('clear');

  static Future<bool> schedule(
    String account,
    Iterable<ExpiryItem> products,
    KitchenPreferences preferences,
  ) {
    if (!preferences.reminders) return clear();
    final dates = reminderPlan(products, preferences, DateTime.now());
    return _invoke(
      'schedule',
      jsonEncode({
        'account': account,
        'minutes': preferences.minutes,
        'groups': {
          for (final entry in dates.entries)
            '${entry.key}': {
              'count': entry.value.length,
              'lines': entry.value.take(6).toList(),
            },
        },
      }),
    );
  }
}
