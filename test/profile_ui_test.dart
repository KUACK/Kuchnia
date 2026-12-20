import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuchnia/models/kitchen_preferences.dart';
import 'package:kuchnia/screens/profile_screen.dart';
import 'package:kuchnia/screens/household_screen.dart';
import 'package:kuchnia/screens/notifications_screen.dart';
import 'package:kuchnia/widgets/kitchen_frame.dart';
import 'package:kuchnia/widgets/kitchen_scope.dart';
import 'package:kuchnia/widgets/shopping_inbox.dart';

class _User extends Fake implements User {
  @override
  String get uid => 'ja';
  @override
  String get email => 'test@example.org';
}

Widget frame(Widget page, String theme) => KitchenScope(
  user: _User(),
  profile: const {'displayName': 'Ala', 'householdId': 'dom'},
  house: const {
    'name': 'Dom',
    'memberIds': ['ja', 'ola'],
    'ownerId': 'ja',
  },
  preferences: const KitchenPreferences(),
  child: Inbox(
    failed: false,
    groups: const [],
    latest: null,
    child: KitchenFrame(page, theme: theme),
  ),
);

void main() {
  for (final theme in ['light', 'dark']) {
    testWidgets('Profil i ustawienia przy szerokości 320 dp · $theme', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        frame(const ProfileScreen(householdId: 'dom'), theme),
      );
      expect(find.text('Ala'), findsWidgets);
      await tester.ensureVisible(find.text('Spiżarnia i Start'));
      await tester.tap(find.text('Spiżarnia i Start'));
      await tester.pumpAndSettle();
      expect(find.text('7 dni'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Domownicy i menu właściciela · $theme', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(frame(const HouseholdScreen(), theme));
      await tester.pumpAndSettle();
      expect(find.text('Ala (Ty)'), findsOneWidget);
      await tester.tap(find.byTooltip('Zarządzaj domownikiem'));
      await tester.pumpAndSettle();
      expect(find.text('Przekaż własność'), findsOneWidget);
      expect(find.text('Usuń z domu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Edycja progów i wyciszenie · $theme', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(frame(const NotificationsScreen(), theme));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Nabiał'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nabiał'));
      await tester.pumpAndSettle();
      expect(find.textContaining('7 dni przed terminem'), findsOneWidget);
      await tester.tap(find.text('30 dni'));
      await tester.pumpAndSettle();
      expect(find.textContaining('30 dni przed terminem'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.textContaining('30 dni przed terminem'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
