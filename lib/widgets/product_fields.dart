import 'package:flutter/material.dart';

/// Provides a common surface for one or more related controls.
class ProductFieldGroup extends StatelessWidget {
  const ProductFieldGroup({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const line = UnderlineInputBorder(borderRadius: BorderRadius.zero);
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: InputDecorationTheme(
          data: InputDecorationThemeData(
            border: line,
            enabledBorder: line.copyWith(
              borderSide: BorderSide(color: colors.outline),
            ),
            focusedBorder: line.copyWith(
              borderSide: BorderSide(color: colors.primary, width: 2),
            ),
            floatingLabelBehavior: FloatingLabelBehavior.always,
            floatingLabelStyle: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: MediaQuery.textScalerOf(context).scale(18) > 30
                  ? 16
                  : 18,
            ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 5),
            suffixIconConstraints: const BoxConstraints(minWidth: 22),
            errorMaxLines: 5,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Let each field use a whole row if its label would otherwise be truncated.
class PackageFields extends StatelessWidget {
  const PackageFields({super.key, required this.size, required this.unit});

  final Widget size;
  final Widget unit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(18) / 18;
        final sideBySide = constraints.maxWidth >= 334 * scale;
        final unitWidth = sideBySide ? 120 * scale : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: sideBySide
                  ? constraints.maxWidth - unitWidth - 10
                  : constraints.maxWidth,
              child: ProductFieldGroup(child: size),
            ),
            SizedBox(
              width: unitWidth,
              child: ProductFieldGroup(child: unit),
            ),
          ],
        );
      },
    );
  }
}
