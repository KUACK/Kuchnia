import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AppNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const AppNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(),
        NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          animationDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : null,
          destinations: [
            const NavigationDestination(
              icon: Icon(LucideIcons.house),
              label: 'Start',
            ),
            const NavigationDestination(
              icon: Icon(LucideIcons.refrigerator),
              label: 'Spiżarnia',
            ),
            Semantics(
              label: 'Lista zakupów',
              button: true,
              excludeSemantics: true,
              onTap: () => onDestinationSelected(2),
              child: const NavigationDestination(
                icon: Icon(LucideIcons.shoppingBag),
                label: 'Zakupy',
                tooltip: 'Lista zakupów',
              ),
            ),
            Semantics(
              label: 'Przepisy, wkrótce',
              button: true,
              excludeSemantics: true,
              onTap: () => onDestinationSelected(3),
              child: const NavigationDestination(
                icon: _RecipesIcon(),
                label: 'Przepisy',
                tooltip: 'Przepisy, wkrótce',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RecipesIcon extends StatelessWidget {
  const _RecipesIcon();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Badge(
            backgroundColor: theme.colorScheme.primaryContainer,
            textColor: theme.colorScheme.onPrimaryContainer,
            textStyle: theme.textTheme.labelSmall!.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
              height: 1.1,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 7),
            label: const Text('Wkrótce'),
          ),
        ),
        const SizedBox(height: 2),
        const Icon(LucideIcons.bookOpen, size: 20),
      ],
    );
  }
}
