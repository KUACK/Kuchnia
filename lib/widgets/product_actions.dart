import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Shared footer outside the scrollable area on Start and Spiżarnia.
class AddProductBar extends StatelessWidget {
  const AddProductBar({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(LucideIcons.plus, size: 22),
              label: const Text('Dodaj produkt', textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}

class SecondaryAction extends StatelessWidget {
  const SecondaryAction({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.tonalIcon(
      onPressed: onPressed,
      icon: Icon(icon, size: 19),
      label: Text(label, textAlign: TextAlign.center),
      style: FilledButton.styleFrom(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        textStyle: Theme.of(
          context,
        ).textTheme.titleMedium!.copyWith(fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }
}

class ProductFormLayout extends StatelessWidget {
  const ProductFormLayout({
    super.key,
    required this.keyboardVisible,
    required this.onScan,
    required this.onSave,
    required this.saving,
    required this.fields,
  });

  final bool keyboardVisible;
  final VoidCallback? onScan;
  final VoidCallback? onSave;
  final bool saving;
  final Widget fields;

  @override
  Widget build(BuildContext context) {
    final scan = SecondaryAction(
      onPressed: onScan,
      icon: LucideIcons.scanBarcode,
      label: 'Wyszukaj po kodzie',
    );
    final save = FilledButton.icon(
      onPressed: onSave,
      icon: saving
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(LucideIcons.check),
      label: Text(
        saving ? 'Zapisywanie...' : 'Zapisz produkt',
        textAlign: TextAlign.center,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scrollScan = keyboardVisible || constraints.maxHeight < 360;
        // In landscape with a tall keyboard even the save button can fill the viewport.
        final scrollSave = constraints.maxHeight < 160;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    fields,
                    if (scrollScan) ...[const SizedBox(height: 16), scan],
                    if (scrollSave) ...[const SizedBox(height: 12), save],
                  ],
                ),
              ),
            ),
            if (!scrollSave)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  keyboardVisible ? 8 : 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!scrollScan) ...[scan, const SizedBox(height: 12)],
                    save,
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
