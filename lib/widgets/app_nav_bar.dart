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
            const NavigationDestination(
              icon: Icon(LucideIcons.bookOpen),
              label: 'Przepisy',
            ),
          ],
        ),
      ],
    );
  }
}
