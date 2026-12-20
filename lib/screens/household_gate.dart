import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/kitchen_preferences.dart';
import '../services/households.dart';
import '../services/local_reminders.dart';
import '../widgets/kitchen_frame.dart';
import '../widgets/kitchen_scope.dart';
import '../widgets/shopping_inbox.dart';
import 'home_screen.dart';
import 'household_setup_screen.dart';

class HouseholdGate extends StatefulWidget {
  const HouseholdGate({super.key, required this.user});
  final User user;

  @override
  State<HouseholdGate> createState() => _HouseholdGateState();
}

class _HouseholdGateState extends State<HouseholdGate> {
  late final _profiles = Households(widget.user).profile
      .snapshots(includeMetadataChanges: true)
      .where(
        (doc) =>
            !doc.metadata.hasPendingWrites ||
            doc.data()?['householdId'] == _active,
      );
  String? _active;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Data>>(
      stream: _profiles,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const SessionStatus(
            message:
                'Nie udało się odczytać profilu. Sprawdź połączenie i reguły Firestore.',
          );
        }
        if (!snapshot.hasData) return const SessionStatus();
        final document = snapshot.data!;
        final profile = document.data() ?? {};
        final id = profile['householdId'];
        // Do not open the new home until the server confirms the invitation.
        _active = id is String ? id : null;
        if (id is! String || id.isEmpty) {
          if (!document.metadata.isFromCache) LocalReminders.clear();
          return KitchenFrame(
            HouseholdSetupScreen(
              user: widget.user,
              personalHome: profile['personalHome'] as String?,
            ),
          );
        }
        return _ActiveHome(
          key: ValueKey(id),
          user: widget.user,
          id: id,
          profile: profile,
        );
      },
    );
  }
}

class _ActiveHome extends StatefulWidget {
  const _ActiveHome({
    super.key,
    required this.user,
    required this.id,
    required this.profile,
  });
  final User user;
  final String id;
  final Data profile;

  @override
  State<_ActiveHome> createState() => _ActiveHomeState();
}

class _ActiveHomeState extends State<_ActiveHome> {
  late final _house = Households(widget.user).home(widget.id).snapshots();
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Data>>(
      stream: _house,
      builder: (context, snapshot) {
        if (snapshot.hasError || (snapshot.hasData && !snapshot.data!.exists)) {
          LocalReminders.clear();
          return KitchenFrame(
            Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Nie udało się otworzyć domu.'),
                    TextButton(
                      onPressed: FirebaseAuth.instance.signOut,
                      child: const Text('Wyloguj się'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) return const SessionStatus();
        final preferences = KitchenPreferences.fromData(
          widget.profile['preferences'],
        );
        return KitchenScope(
          user: widget.user,
          profile: widget.profile,
          house: snapshot.data!.data()!,
          preferences: preferences,
          child: ShoppingInbox(
            messenger: _messenger,
            child: KitchenFrame(
              HomeScreen(householdId: widget.id),
              theme: preferences.theme,
              messenger: _messenger,
            ),
          ),
        );
      },
    );
  }
}
