import 'package:flutter/material.dart';

AppBar productHeader(
  BuildContext context,
  Widget title, {
  bool showBack = true,
  List<Widget>? actions,
}) {
  final theme = Theme.of(context);
  final hasBack = showBack && Navigator.canPop(context);
  return AppBar(
    automaticallyImplyLeading: hasBack,
    toolbarHeight: 76,
    titleSpacing: hasBack ? 0 : 20,
    actionsPadding: const EdgeInsets.only(right: 12),
    actions: actions,
    title: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: DefaultTextStyle(
        style: theme.textTheme.headlineLarge!.copyWith(fontSize: 32),
        child: title,
      ),
    ),
  );
}

class KitchenWordmark extends StatelessWidget {
  const KitchenWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Kuchnia+',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Kuchnia', style: Theme.of(context).textTheme.headlineLarge),
          CustomPaint(
            size: const Size(32, 54),
            painter: _BasilPainter(Theme.of(context).colorScheme.primary),
          ),
        ],
      ),
    );
  }
}

class _BasilPainter extends CustomPainter {
  const _BasilPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(18, 12)
        ..quadraticBezierTo(10, 12, 9, 3)
        ..quadraticBezierTo(18, 4, 18, 12)
        ..lineTo(18, 17)
        ..quadraticBezierTo(18, 8, 27, 9)
        ..quadraticBezierTo(25, 16, 19, 16)
        ..lineTo(19, 19)
        ..lineTo(18, 19)
        ..close(),
      paint,
    );
    paint
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;
    canvas.drawLine(const Offset(6, 30), const Offset(22, 30), paint);
    canvas.drawLine(const Offset(14, 22), const Offset(14, 38), paint);
  }

  @override
  bool shouldRepaint(_BasilPainter oldDelegate) => oldDelegate.color != color;
}
