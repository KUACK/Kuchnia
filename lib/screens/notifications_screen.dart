import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/kitchen_preferences.dart';
import '../services/local_reminders.dart';
import '../widgets/kitchen_scope.dart';
import '../widgets/settings_ui.dart';
import '../widgets/shopping_inbox.dart';

String _dayLabel(int day) => switch (day) {
  0 => 'w dniu terminu',
  1 => '1 dzień',
  _ => '$day dni',
};

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.products = const []});
  final List<ExpiryItem> products;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with WidgetsBindingObserver {
  bool? _allowed;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  Future<void> _check() async {
    final allowed = await LocalReminders.allowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _toggle(bool enabled) async {
    if (_requesting) return;
    final kitchen = KitchenScope.of(context);
    setState(() => _requesting = true);
    if (enabled) {
      final granted = await LocalReminders.request();
      if (!mounted) return;
      setState(() => _allowed = granted);
      if (!granted) {
        setState(() => _requesting = false);
        return;
      }
    }
    await runSetting(context, () => kitchen.save('reminders', enabled));
    if (mounted) setState(() => _requesting = false);
  }

  @override
  Widget build(BuildContext context) {
    final kitchen = KitchenScope.of(context);
    final prefs = kitchen.preferences;
    final time = TimeOfDay(
      hour: prefs.minutes ~/ 60,
      minute: prefs.minutes % 60,
    );
    final inbox = Inbox.of(context);
    final latest = inbox.latest;
    final now = DateTime.now();
    final today =
        reminderPlan(widget.products, prefs, now)[now.year * 10000 +
            now.month * 100 +
            now.day] ??
        const <String>[];
    return SettingsPage('Powiadomienia', [
      if (today.isNotEmpty)
        SettingsGroup([
          for (final line in today)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              child: Text(line),
            ),
        ], title: 'Dzisiejsze przypomnienia · ${today.length}'),
      if (inbox.groups.isNotEmpty)
        SettingsGroup([
          for (final group in inbox.groups)
            Setting(
              Icons.shopping_bag_outlined,
              kitchen.memberName(group.first.actor),
              detail:
                  '${group.first.at.day}.${group.first.at.month} · ${TimeOfDay.fromDateTime(group.first.at).format(context)}\n'
                  'Na liście zakupów: ${group.map((e) => e.name).join(', ')}',
            ),
          TextButton(
            onPressed: latest == null
                ? null
                : () => runSetting(
                    context,
                    () => kitchen.service.profile.update({
                      'shoppingReadAt': latest,
                    }),
                  ),
            child: const Text('Oznacz jako przeczytane'),
          ),
        ], title: 'Nowe zakupy'),
      SettingsGroup([
        SwitchListTile(
          title: const Text('Przypomnienia o terminach'),
          subtitle: const Text(
            'Jedno dzienne podsumowanie na telefonie, również po zamknięciu aplikacji.',
          ),
          value: prefs.reminders,
          onChanged: _requesting || !LocalReminders.supported ? null : _toggle,
        ),
        if (_allowed == false && LocalReminders.supported)
          Setting(
            Icons.notifications_off_outlined,
            'Zezwól na powiadomienia',
            detail: 'Android blokuje przypomnienia na tym urządzeniu.',
            onTap: LocalReminders.settings,
          ),
        Setting(
          Icons.schedule,
          'Godzina podsumowania',
          detail:
              'Około ${MaterialLocalizations.of(context).formatTimeOfDay(time, alwaysUse24HourFormat: true)} · czas lokalny',
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: time,
              helpText: 'Godzina przypomnienia',
              cancelText: 'Anuluj',
              confirmText: 'Zapisz',
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(alwaysUse24HourFormat: true),
                child: child!,
              ),
            );
            if (!context.mounted || picked == null) return;
            await runSetting(
              context,
              () => kitchen.save('minutes', picked.hour * 60 + picked.minute),
            );
          },
        ),
      ], title: 'Terminy ważności'),
      SettingsGroup([
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Kolor ostrzegawczy włącza się od pierwszego wybranego dnia. Powiadomienia przychodzą tylko w zaznaczone dni.',
          ),
        ),
        for (final category in productCategories)
          Setting(
            prefs.muted.contains(category)
                ? Icons.notifications_off_outlined
                : Icons.schedule_outlined,
            category,
            detail: prefs.offsets(category).map(_dayLabel).join(' · '),
            onTap: () => openSettings(context, _CategorySettings(category)),
          ),
      ], title: 'Przypomnienia i kolory'),
      SettingsGroup([
        SwitchListTile(
          title: const Text('Zakupy domowników'),
          subtitle: const Text(
            'Nowe i ponownie dodane produkty zobaczysz pod dzwonkiem po synchronizacji. Grupujemy wpisy z dwóch minut.',
          ),
          value: prefs.shopping,
          onChanged: (value) => runSetting(
            context,
            () => kitchen.service.profile.update({
              'preferences.shopping': value,
              'shoppingReadAt': FieldValue.serverTimestamp(),
            }),
          ),
        ),
        if (inbox.failed)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Nie udało się odczytać zakupów. Sprawdź dostęp do domu.',
            ),
          ),
      ], title: 'Lista zakupów'),
    ]);
  }
}

class _CategorySettings extends StatefulWidget {
  const _CategorySettings(this.category);
  final String category;
  @override
  State<_CategorySettings> createState() => _CategorySettingsState();
}

class _CategorySettingsState extends State<_CategorySettings> {
  late Set<int> _selected;
  late bool _muted;
  bool _initialized = false;
  bool _busy = false;
  final _custom = TextEditingController();
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final prefs = KitchenScope.of(context).preferences;
    _selected = prefs.offsets(widget.category).toSet();
    _muted = prefs.muted.contains(widget.category);
    _initialized = true;
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _addDay() {
    final n = int.tryParse(_custom.text.trim());
    setState(() {
      if (n == null || n < 1 || n > 365) {
        _error = 'Wpisz liczbę od 1 do 365.';
        return;
      }
      _error = null;
      _selected.add(n);
      _custom.clear();
    });
  }

  Future<void> _save() async {
    if (_custom.text.trim().isNotEmpty) {
      _addDay();
      if (_error != null) return;
    }
    final kitchen = KitchenScope.of(context);
    final category = widget.category;
    final days = _selected.toList()..sort((a, b) => b.compareTo(a));
    setState(() => _busy = true);
    final ok = await runSetting(
      context,
      () => kitchen.service.profile.update({
        'preferences.days.$category': days,
        'preferences.muted': _muted
            ? FieldValue.arrayUnion([category])
            : FieldValue.arrayRemove([category]),
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final options = {30, 14, 7, 5, 3, 2, 1, 0, ..._selected}.toList()
      ..sort((a, b) => b.compareTo(a));
    final colors = Theme.of(context).colorScheme;
    return SettingsPage(widget.category, [
      SettingsGroup([
        SwitchListTile(
          title: const Text('Uwzględnij w podsumowaniu'),
          subtitle: const Text('Wyciszenie zachowa kolory w spiżarni.'),
          value: !_muted,
          onChanged: (v) => setState(() => _muted = !v),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ile dni przed terminem?',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final day in options)
                    FilterChip(
                      selected: _selected.contains(day),
                      label: Text(_dayLabel(day)),
                      onSelected: (checked) => setState(() {
                        if (checked) {
                          _selected.add(day);
                        } else {
                          _selected.remove(day);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _custom,
                onSubmitted: (_) => _addDay(),
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Własny próg (1–365)',
                  errorText: _error,
                  suffixIcon: IconButton(
                    tooltip: 'Dodaj próg',
                    icon: const Icon(Icons.add),
                    onPressed: _addDay,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (_selected.isEmpty)
                Text(
                  'Wybierz przynajmniej jeden próg.',
                  style: TextStyle(color: colors.error),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Wyróżnienie w spiżarni · ${_dayLabel(options.firstWhere(_selected.contains))}${_selected.length == 1 && _selected.contains(0) ? '' : ' przed terminem'}',
                    style: TextStyle(color: colors.onTertiaryContainer),
                  ),
                ),
            ],
          ),
        ),
      ]),
      FilledButton(
        onPressed: _busy || _selected.isEmpty ? null : _save,
        child: const Text('Zapisz ustawienia'),
      ),
      TextButton(
        onPressed: () => setState(() {
          _selected = defaultReminderDays[widget.category]!.toSet();
          _muted = false;
          _error = null;
          _custom.clear();
        }),
        child: const Text('Przywróć domyślne'),
      ),
    ]);
  }
}
