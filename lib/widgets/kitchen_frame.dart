import 'package:flutter/material.dart';

import '../theme/kuchnia_theme.dart';

class KitchenFrame extends StatelessWidget {
  const KitchenFrame(
    this.home, {
    super.key,
    this.theme = 'system',
    this.messenger,
  });
  final Widget home;
  final String theme;
  final GlobalKey<ScaffoldMessengerState>? messenger;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kuchnia+',
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: messenger,
    theme: kuchniaTheme(Brightness.light),
    darkTheme: kuchniaTheme(Brightness.dark),
    themeMode: switch (theme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    },
    home: home,
  );
}

class SessionStatus extends StatelessWidget {
  const SessionStatus({super.key, this.message});
  final String? message;
  @override
  Widget build(BuildContext context) => KitchenFrame(
    Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: message == null
              ? const CircularProgressIndicator()
              : Text(message!, textAlign: TextAlign.center),
        ),
      ),
    ),
  );
}
