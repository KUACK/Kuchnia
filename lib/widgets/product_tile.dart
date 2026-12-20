import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The screens supply the existing day count and urgency, including their
/// handling of products without an expiration date.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.name,
    required this.quantity,
    required this.category,
    required this.imageUrl,
    required this.date,
    required this.days,
    required this.isSoon,
    this.featured = false,
    this.dense = false,
    this.onTap,
  });

  final String name;
  final String quantity;
  final String category;
  final String? imageUrl;
  final DateTime? date;
  final int? days;
  final bool isSoon;
  final bool featured;
  final bool dense;
  final VoidCallback? onTap;

  String get _status => switch (days) {
    null => 'Bez terminu',
    -1 => '1 dzień po terminie',
    final int n when n < 0 => '${-n} dni po terminie',
    0 => 'Termin dzisiaj',
    1 => 'Termin jutro',
    final int n => 'Za $n dni',
  };

  String get _details {
    final value = date;
    if (value == null) return quantity;
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$quantity · $day.$month.${value.year}';
  }

  bool get _expired => days != null && days! < 0;
  bool get _urgent => _expired || isSoon;

  TextStyle _detailStyle(ThemeData theme) {
    final body = theme.textTheme.bodyMedium!;
    return dense ? body.copyWith(fontSize: 13, height: 1.25) : body;
  }

  Widget _buildStatus(ThemeData theme) {
    final colors = theme.colorScheme;
    final type = featured ? theme.textTheme.titleLarge! : _detailStyle(theme);
    if (!_urgent) {
      return Text(
        _status,
        style: type.copyWith(color: colors.onSurfaceVariant),
      );
    }
    final ink = _expired ? colors.onErrorContainer : colors.onTertiaryContainer;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          _expired ? LucideIcons.triangleAlert : LucideIcons.clock,
          size: featured ? 19 : 14,
          color: ink,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            _status,
            style: type.copyWith(color: ink, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
    if (featured) return label;
    return Container(
      padding: dense
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
          : const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _expired ? colors.errorContainer : colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: label,
    );
  }

  Widget _buildDescription(ThemeData theme) {
    final detailStyle = _detailStyle(
      theme,
    ).copyWith(color: theme.colorScheme.onSurfaceVariant);
    if (dense) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            style: theme.textTheme.titleMedium!.copyWith(
              fontSize: 15,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 3),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 3,
            children: [
              Text(_details, style: detailStyle),
              _buildStatus(theme),
            ],
          ),
        ],
      );
    }
    final compact = !featured && onTap == null && !_urgent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (featured) ...[_buildStatus(theme), const SizedBox(height: 8)],
        Text(
          name,
          style: theme.textTheme.titleMedium!.copyWith(
            fontSize: featured ? 17 : 16,
          ),
        ),
        SizedBox(height: featured ? 10 : 4),
        Text(
          compact ? '$quantity · ${_status.toLowerCase()}' : _details,
          style: detailStyle,
        ),
        if (!compact && !featured) ...[
          const SizedBox(height: 4),
          _buildStatus(theme),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final highlighted = featured && _urgent;
    final tint = _expired ? colors.errorContainer : colors.tertiaryContainer;
    final ink = _expired ? colors.onErrorContainer : colors.onTertiaryContainer;
    return Semantics(
      label: '$name, $_details, $_status',
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: highlighted ? tint : colors.surfaceContainerLow,
        borderRadius: featured ? BorderRadius.circular(24) : null,
        clipBehavior: featured ? Clip.antiAlias : Clip.none,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              if (highlighted)
                Positioned(
                  top: -8,
                  right: -14,
                  child: Transform.rotate(
                    angle: -0.5,
                    child: Icon(
                      LucideIcons.leaf,
                      size: 78,
                      color: ink.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              Padding(
                padding: dense
                    ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                    : EdgeInsets.all(featured ? 18 : 14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final largePhoto =
                        featured &&
                        constraints.maxWidth >= 284 &&
                        MediaQuery.textScalerOf(context).scale(16) <= 20;
                    final (photoSize, gap) = switch ((dense, largePhoto)) {
                      (true, _) => (44.0, 10.0),
                      (false, true) => (80.0, 18.0),
                      (false, false) => (56.0, 12.0),
                    };
                    return Row(
                      children: [
                        ProductThumbnail(
                          imageUrl: imageUrl,
                          category: category,
                          size: photoSize,
                        ),
                        SizedBox(width: gap),
                        Expanded(child: _buildDescription(theme)),
                        if (onTap != null) ...[
                          SizedBox(width: dense ? 4 : 6),
                          Icon(
                            LucideIcons.chevronRight,
                            color: colors.onSurfaceVariant,
                            size: 18,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProductThumbnail extends StatelessWidget {
  const ProductThumbnail({
    super.key,
    required this.category,
    required this.imageUrl,
    this.size = 56,
  });

  final String category;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final icon = switch (category) {
      'Nabiał' => LucideIcons.cheese,
      'Mięso i ryby' => LucideIcons.fish,
      'Warzywa' => LucideIcons.leaf,
      'Owoce' => LucideIcons.apple,
      'Pieczywo' => LucideIcons.croissant,
      'Produkty suche' => LucideIcons.wheat,
      'Napoje' => LucideIcons.glassWater,
      _ => null,
    };
    final placeholder = ColoredBox(
      color: colors.primaryContainer,
      child: Center(
        child: icon == null
            ? CustomPaint(
                size: Size.square(size * 0.5),
                painter: _JarPainter(colors.onPrimaryContainer),
              )
            : Icon(icon, size: size * 0.5, color: colors.onPrimaryContainer),
      ),
    );
    final url = imageUrl;
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: url == null
            ? placeholder
            : ColoredBox(
                color: Colors.white,
                child: CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  httpHeaders: const {
                    'User-Agent':
                        'KuchniaPlus/1.0.0 (Android; grzegorzloban@gmail.com)',
                  },
                  placeholder: (context, url) => placeholder,
                  errorWidget: (context, url, error) => placeholder,
                ),
              ),
      ),
    );
  }
}

class _JarPainter extends CustomPainter {
  const _JarPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;
    canvas.save();
    canvas.scale(size.width / 24);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(5, 2, 19, 6),
        const Radius.circular(1.5),
      ),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(7, 6)
        ..cubicTo(7, 9, 4, 8, 4, 12)
        ..lineTo(4, 19)
        ..quadraticBezierTo(4, 22, 7, 22)
        ..lineTo(17, 22)
        ..quadraticBezierTo(20, 22, 20, 19)
        ..lineTo(20, 12)
        ..cubicTo(20, 8, 17, 9, 17, 6)
        ..moveTo(4, 12)
        ..lineTo(20, 12)
        ..moveTo(4, 18)
        ..lineTo(20, 18),
      stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_JarPainter oldDelegate) => oldDelegate.color != color;
}
