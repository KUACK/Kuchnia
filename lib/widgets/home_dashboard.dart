import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/product_lists.dart';

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({
    super.key,
    required this.productCount,
    this.previewSize = homePreviewSize,
    required this.productBuilder,
    required this.stats,
    required this.onEdit,
  });

  final int productCount;
  final int previewSize;
  final IndexedWidgetBuilder productBuilder;
  final Widget stats;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 14),
      child: Text('Najbliższe terminy', style: theme.textTheme.titleLarge),
    );
    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        stats,
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: onEdit,
          icon: const Icon(LucideIcons.pencil, size: 17),
          label: Text(
            'Usuń / Edytuj',
            style: theme.textTheme.titleMedium!.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (productCount <= previewSize) {
            // Static rows. Only the entire page can move if the content
            // cannot fit, for example with large accessibility text.
            return SingleChildScrollView(
              primary: false,
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        if (productCount == 0)
                          Material(
                            color: theme.colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(24),
                            child: const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Brak produktów z nadchodzącym terminem ważności.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        for (var i = 0; i < productCount; i++)
                          _buildRow(context, i),
                      ],
                    ),
                    footer,
                  ],
                ),
              ),
            );
          }

          // On very short screens let the controls scroll with the list
          // so they cannot crowd the products out of the viewport.
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final pinFooter = constraints.maxHeight >= 120 + 160 * scale;
          final list = CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: heading),
              SliverList.builder(
                itemCount: productCount,
                itemBuilder: _buildRow,
              ),
              if (!pinFooter) SliverToBoxAdapter(child: footer),
            ],
          );
          if (!pinFooter) return list;
          return Column(
            children: [
              Expanded(child: list),
              footer,
            ],
          );
        },
      ),
    );
  }

  Widget _buildRow(BuildContext context, int index) {
    final tile = productBuilder(context, index);
    if (index == 0) {
      return Padding(padding: const EdgeInsets.only(bottom: 12), child: tile);
    }

    const radius = Radius.circular(24);
    final last = index == productCount - 1;
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: index == 1 ? radius : Radius.zero,
        bottom: last ? radius : Radius.zero,
      ),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [tile, if (!last) const Divider(indent: 82, endIndent: 16)],
        ),
      ),
    );
  }
}
