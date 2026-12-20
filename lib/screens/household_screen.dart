import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../widgets/kitchen_scope.dart';
import '../widgets/settings_ui.dart';

class HouseholdScreen extends StatelessWidget {
  const HouseholdScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final kitchen = KitchenScope.of(context);
    final db = kitchen.service;
    final id = kitchen.id;
    final name = kitchen.house['name'] as String? ?? 'Twój dom';
    final code = kitchen.house['inviteCode'];
    final issued = kitchen.house['inviteAt'];
    final expires = issued is Timestamp
        ? issued.toDate().add(const Duration(hours: 24))
        : null;
    final valid = expires != null && DateTime.now().isBefore(expires);

    Future<void> manage(String uid, bool transfer) async {
      final person = kitchen.memberName(uid);
      final yes = await confirmAction(
        context,
        transfer ? 'Przekazać zarządzanie?' : 'Usunąć domownika?',
        transfer
            ? '$person przejmie zarządzanie domem i zaproszeniami. Pozostaniesz domownikiem.'
            : '$person straci dostęp do wspólnej spiżarni i listy zakupów. Produkty pozostaną w domu.',
        transfer ? 'Przekaż' : 'Usuń',
      );
      if (!context.mounted || !yes) return;
      await runSetting(
        context,
        () => transfer ? db.transfer(id, uid) : db.remove(id, uid),
      );
    }

    return SettingsPage('Twój dom', [
      SettingsGroup([
        Setting(
          Icons.home_outlined,
          name,
          detail: kitchen.owner ? 'Zmień nazwę domu' : 'Wspólna spiżarnia',
          onTap: !kitchen.owner
              ? null
              : () async {
                  final next = await askText(
                    context,
                    'Nazwa domu',
                    initial: name,
                  );
                  if (next != null && context.mounted) {
                    await runSetting(
                      context,
                      () => db.home(id).update({'name': next}),
                    );
                  }
                },
        ),
      ]),
      SettingsGroup([
        for (final uid in kitchen.members)
          Setting(
            Icons.person_outline,
            kitchen.memberName(uid) + (uid == kitchen.user.uid ? ' (Ty)' : ''),
            detail: uid == kitchen.house['ownerId'] ? 'Właściciel' : 'Domownik',
            trailing: kitchen.owner && uid != kitchen.user.uid
                ? PopupMenuButton<bool>(
                    tooltip: 'Zarządzaj domownikiem',
                    onSelected: (transfer) => manage(uid, transfer),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: true,
                        child: Text('Przekaż własność'),
                      ),
                      PopupMenuItem(value: false, child: Text('Usuń z domu')),
                    ],
                  )
                : null,
          ),
      ], title: 'Domownicy · ${kitchen.members.length}'),
      if (kitchen.owner) ...[
        SettingsGroup([
          if (code is String)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (valid) ...[
                    SelectableText(
                      code,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Kod jednorazowy. Ważny do ${expires.day}.${expires.month} o ${TimeOfDay.fromDateTime(expires).format(context)}.',
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.copy),
                      label: const Text('Kopiuj kod'),
                      onPressed: () => runSetting(
                        context,
                        () => Clipboard.setData(ClipboardData(text: code)),
                        success: 'Skopiowano kod zaproszenia.',
                      ),
                    ),
                  ] else
                    const Text('Kod wygasł lub czeka na synchronizację.'),
                  TextButton(
                    onPressed: () =>
                        runSetting(context, () => db.invite(id, cancel: true)),
                    child: const Text('Unieważnij kod'),
                  ),
                ],
              ),
            ),
          if (!valid)
            Setting(
              Icons.person_add_alt,
              'Zaproś domownika',
              detail: 'Utwórz jednorazowy kod na 24 godziny',
              onTap: () => runSetting(context, () => db.invite(id)),
            ),
        ], title: 'Zaproszenia'),
        if (kitchen.members.length == 1 &&
            kitchen.profile['personalHome'] == null)
          SettingsGroup([
            Setting(
              Icons.group_add_outlined,
              'Dołącz do innego domu',
              detail:
                  'Ta spiżarnia zostanie zachowana. Wrócisz do niej po opuszczeniu wspólnego domu.',
              onTap: () async {
                final input = await askText(
                  context,
                  'Kod zaproszenia',
                  maxLength: 20,
                  action: 'Dołącz',
                );
                if (context.mounted && input != null) {
                  await runSetting(
                    context,
                    () => db.join(input, personalHome: id),
                  );
                }
              },
            ),
          ])
        else
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(
              'Aby opuścić dom, przekaż jego własność innemu domownikowi.',
            ),
          ),
      ] else
        OutlinedButton(
          child: const Text('Opuść dom'),
          onPressed: () async {
            final leave = await confirmAction(
              context,
              'Opuścić dom?',
              'Utracisz dostęp do produktów i zakupów w domu „$name”.',
              'Opuść dom',
            );
            if (context.mounted && leave) {
              await runSetting(context, () => db.remove(id, kitchen.user.uid));
            }
          },
        ),
      const SizedBox(height: 12),
      ExpansionTile(
        title: const Text('Dane techniczne'),
        children: [
          SelectableText('Identyfikator domu\n$id'),
          const Text('Do dołączenia potrzebny jest kod zaproszenia.'),
        ],
      ),
    ]);
  }
}
