import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/kitchen_preferences.dart';
import '../services/local_reminders.dart';
import '../widgets/kitchen_scope.dart';
import '../widgets/settings_ui.dart';
import 'household_screen.dart';
import 'notifications_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.householdId});
  final String householdId;

  @override
  Widget build(BuildContext context) {
    final kitchen = KitchenScope.of(context);
    final theme = Theme.of(context);
    final prefs = kitchen.preferences;
    final email = kitchen.user.email;
    final display = kitchen.displayName;
    return SettingsPage('Profil', [
      Container(
        padding: const EdgeInsets.all(20),
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: theme.colorScheme.onPrimary,
              child: display.isEmpty
                  ? const Icon(Icons.person_outline, size: 28)
                  : Text(display.characters.first.toUpperCase()),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    display.isEmpty ? 'Twoje konto' : display,
                    style: theme.textTheme.titleLarge,
                  ),
                  if (email != null) SelectableText(email),
                ],
              ),
            ),
          ],
        ),
      ),
      SettingsGroup([
        Setting(
          Icons.edit_outlined,
          'Nazwa wyświetlana',
          detail: display.isEmpty ? 'Dodaj imię dla domowników' : display,
          onTap: () async {
            final name = await askText(
              context,
              'Jak się nazywasz?',
              initial: display,
              maxLength: 40,
            );
            if (context.mounted && name != null && name != display) {
              await runSetting(
                context,
                () => kitchen.service.changeName(householdId, name),
              );
            }
          },
        ),
        if (email != null)
          Setting(
            Icons.lock_outline,
            'Zmień hasło',
            detail: 'Link do zmiany hasła na e-mail',
            onTap: () async {
              final send = await confirmAction(
                context,
                'Zmienić hasło?',
                'Wyślemy link na adres $email.',
                'Wyślij link',
              );
              if (context.mounted && send) {
                await runSetting(
                  context,
                  () => FirebaseAuth.instance.sendPasswordResetEmail(
                    email: email,
                  ),
                  success: 'Sprawdź skrzynkę pocztową.',
                );
              }
            },
          ),
      ]),
      SettingsGroup([
        Setting(
          Icons.home_outlined,
          kitchen.house['name'] as String? ?? 'Twój dom',
          detail: 'Domownicy (${kitchen.members.length}) i zaproszenia',
          onTap: () => openSettings(context, const HouseholdScreen()),
        ),
        Setting(
          Icons.kitchen_outlined,
          'Spiżarnia i Start',
          detail: 'Widok list, liczba produktów i motyw',
          onTap: () => openSettings(context, const PantryPreferencesScreen()),
        ),
        Setting(
          Icons.notifications_none,
          'Powiadomienia',
          detail: prefs.reminders
              ? 'Terminy, godzina i zakupy'
              : 'Ustaw przypomnienia i zakupy',
          onTap: () => openSettings(context, const NotificationsScreen()),
        ),
      ], title: 'Twoja kuchnia'),
      OutlinedButton.icon(
        icon: const Icon(Icons.logout),
        label: const Text('Wyloguj się'),
        onPressed: () async {
          final confirmed = await confirmAction(
            context,
            'Wylogować się?',
            'Dom i produkty pozostaną zapisane. Przypomnienia na tym urządzeniu zostaną wyłączone do ponownego logowania.',
            'Wyloguj się',
          );
          if (!context.mounted || !confirmed) return;
          await runSetting(context, () async {
            await FirebaseAuth.instance.signOut();
            await LocalReminders.clear();
          });
        },
      ),
    ]);
  }
}

class PantryPreferencesScreen extends StatelessWidget {
  const PantryPreferencesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final kitchen = KitchenScope.of(context);
    final prefs = kitchen.preferences;
    void save(String field, Object value) {
      runSetting(context, () => kitchen.save(field, value));
    }

    Widget choices<T extends Object>(
      String title,
      String field,
      T selected,
      Map<T, String> options,
    ) => Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final item in options.entries)
                ChoiceChip(
                  selected: selected == item.key,
                  label: Text(item.value),
                  onSelected: (_) => save(field, item.key),
                ),
            ],
          ),
        ],
      ),
    );
    return SettingsPage('Spiżarnia i Start', [
      SettingsGroup([
        choices(
          'Pokaż terminy z najbliższych dni',
          'previewDays',
          prefs.previewDays,
          {for (final day in KitchenPreferences.windows) day: '$day dni'},
        ),
        choices(
          'Minimalna liczba produktów',
          'previewSize',
          prefs.previewSize,
          {for (final size in KitchenPreferences.sizes) size: '$size'},
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Gdy produktów jest mniej, Start uzupełni listę kolejnymi najbliższymi terminami.',
          ),
        ),
      ], title: 'Start'),
      SettingsGroup([
        SwitchListTile(
          title: const Text('Grupuj kategoriami'),
          subtitle: Text(
            prefs.groupCategories
                ? 'Pierwsza będzie kategoria z najbliższym terminem.'
                : 'Jedna lista od najbliższego terminu.',
          ),
          value: prefs.groupCategories,
          onChanged: (v) => save('groupCategories', v),
        ),
        Setting(
          Icons.palette_outlined,
          'Kolory terminów',
          detail: 'Ustaw progi dla każdej kategorii',
          onTap: () => openSettings(context, const NotificationsScreen()),
        ),
      ], title: 'Spiżarnia'),
      SettingsGroup([
        choices('Motyw aplikacji', 'theme', prefs.theme, {
          'system': 'Systemowy',
          'light': 'Jasny',
          'dark': 'Ciemny',
        }),
      ]),
    ]);
  }
}
