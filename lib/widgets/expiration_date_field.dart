import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'product_actions.dart';

class ExpirationDateField extends StatelessWidget {
  final DateTime? date;
  final bool withoutExpirationDate;
  final bool enabled;
  final ValueChanged<DateTime> onDateSelected;
  final VoidCallback onWithoutExpirationDate;
  final VoidCallback? onScanRequested;

  const ExpirationDateField({
    super.key,
    required this.date,
    required this.withoutExpirationDate,
    required this.enabled,
    required this.onDateSelected,
    required this.onWithoutExpirationDate,
    this.onScanRequested,
  });

  String _formatDate(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day.$month.${value.year}';
  }

  DateTime _dateAfter(int days) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + days);
  }

  bool _matchesDays(int days) {
    final current = date;
    if (withoutExpirationDate || current == null) return false;
    final target = _dateAfter(days);
    return current.year == target.year &&
        current.month == target.month &&
        current.day == target.day;
  }

  Future<void> _chooseDate(BuildContext context) async {
    if (!enabled) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialDate = date ?? today;
    final defaultFirstDate = DateTime(2000);
    final defaultLastDate = DateTime(today.year + 30, 12, 31);

    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: initialDate.isBefore(defaultFirstDate)
          ? initialDate
          : defaultFirstDate,
      lastDate: initialDate.isAfter(defaultLastDate)
          ? initialDate
          : defaultLastDate,
    );

    if (!context.mounted || selected == null) return;
    onDateSelected(selected);
  }

  @override
  Widget build(BuildContext context) {
    final currentDate = date;

    final String? selectionText = withoutExpirationDate
        ? 'Wybrano: bez terminu'
        : currentDate == null
        ? null
        : 'Termin: ${_formatDate(currentDate)}';

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final calendar = SecondaryAction(
      onPressed: enabled ? () => _chooseDate(context) : null,
      icon: LucideIcons.calendarDays,
      label: 'Wybierz datę',
    );
    final camera = SecondaryAction(
      onPressed: enabled ? onScanRequested : null,
      icon: LucideIcons.camera,
      label: 'Odczytaj datę',
    );

    Widget shortcut(String label, bool selected, VoidCallback select) {
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: enabled ? (_) => select() : null,
        backgroundColor: colors.surfaceContainerLow,
        selectedColor: colors.primaryContainer,
        checkmarkColor: colors.primary,
        showCheckmark: true,
        labelStyle: theme.textTheme.titleMedium!.copyWith(
          fontSize: 14,
          color: enabled ? colors.primary : theme.disabledColor,
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? BorderSide(color: colors.primary, width: 2)
              : BorderSide.none,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        chipAnimationStyle: reducedMotion
            ? ChipAnimationStyle(
                selectAnimation: AnimationStyle.noAnimation,
                avatarDrawerAnimation: AnimationStyle.noAnimation,
                enableAnimation: AnimationStyle.noAnimation,
              )
            : null,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'Termin ważności',
              style: theme.textTheme.titleLarge!.copyWith(fontSize: 20),
            ),
            AnimatedSwitcher(
              duration: reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              child: selectionText == null
                  ? null
                  : Semantics(
                      key: ValueKey(selectionText),
                      liveRegion: true,
                      child: Text(
                        selectionText,
                        style: theme.textTheme.bodyMedium!.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (onScanRequested == null)
          calendar
        else
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth <
                  112 + MediaQuery.textScalerOf(context).scale(15) * 14) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [calendar, const SizedBox(height: 8), camera],
                );
              }
              return Row(
                children: [
                  Expanded(child: calendar),
                  const SizedBox(width: 8),
                  Expanded(child: camera),
                ],
              );
            },
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final days in const [3, 10, 30, 90])
              shortcut(
                '+$days dni',
                _matchesDays(days),
                () => onDateSelected(_dateAfter(days)),
              ),
            shortcut(
              'Bez terminu',
              withoutExpirationDate,
              onWithoutExpirationDate,
            ),
          ],
        ),
      ],
    );
  }
}
