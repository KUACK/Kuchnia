import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/local_reminders.dart';
import '../widgets/kitchen_frame.dart';
import 'household_gate.dart';
import 'login_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final _authStream = FirebaseAuth.instance.authStateChanges().map((user) {
    if (user == null) LocalReminders.clear();
    return user;
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SessionStatus(
            message:
                'Nie udało się sprawdzić stanu logowania. Uruchom aplikację ponownie.',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SessionStatus();
        }
        final user = snapshot.data;
        if (user == null) return const KitchenFrame(LoginScreen());
        return HouseholdGate(key: ValueKey(user.uid), user: user);
      },
    );
  }
}
