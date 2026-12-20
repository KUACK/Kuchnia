import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'product_header.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage(this.title, this.children, {super.key});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: productHeader(context, Text(title)),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
            children: children,
          ),
        ),
      ),
    ),
  );
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup(this.children, {super.key, this.title});
  final String? title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
              child: Text(title!, style: theme.textTheme.titleMedium),
            ),
          Material(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  child,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Setting extends StatelessWidget {
  const Setting(
    this.icon,
    this.title, {
    super.key,
    this.detail,
    this.onTap,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title, style: theme.textTheme.titleMedium),
      subtitle: detail == null ? null : Text(detail!),
      trailing:
          trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right)),
      onTap: onTap,
    );
  }
}

Future<void> openSettings(BuildContext context, Widget page) =>
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

Future<bool> confirmAction(
  BuildContext context,
  String title,
  String detail,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
  int maxLength = 80,
  String? hint,
  String action = 'Zapisz',
}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          autofocus: true,
          initialValue: initial,
          maxLength: maxLength,
          decoration: InputDecoration(hintText: hint),
          onChanged: (text) => update(() => value = text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: value.trim().isEmpty
                ? null
                : () => Navigator.pop(context, value.trim()),
            child: Text(action),
          ),
        ],
      ),
    ),
  );
}

Future<bool> runSetting(
  BuildContext context,
  Future<void> Function() work, {
  String? success,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  var ok = false;
  String? message = success;
  try {
    await work();
    ok = true;
  } on FormatException catch (e) {
    message = e.message;
  } on FirebaseException catch (e) {
    message = switch (e.code) {
      'permission-denied' =>
        'Brak dostępu. Sprawdź uprawnienia lub ważność zaproszenia.',
      'unavailable' || 'network-request-failed' =>
        'Sprawdź połączenie z internetem i spróbuj ponownie.',
      'too-many-requests' => 'Zbyt wiele prób. Spróbuj później.',
      _ => 'Nie udało się zapisać zmiany (${e.code}).',
    };
  } catch (_) {
    message = 'Nie udało się wykonać operacji. Spróbuj ponownie.';
  }
  if (message != null && messenger.mounted) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
  return ok;
}
