import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/kitchen_preferences.dart';
import '../models/product_lists.dart';
import '../navigation/app_navigation.dart';
import '../services/local_reminders.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/home_dashboard.dart';
import '../widgets/kitchen_scope.dart';
import '../widgets/product_actions.dart';
import '../widgets/product_header.dart';
import '../widgets/product_tile.dart';
import '../widgets/shopping_inbox.dart';
import 'add_product_screen.dart';
import 'notifications_screen.dart';
import 'pantry_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  final String householdId;

  const HomeScreen({super.key, required this.householdId});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late KitchenPreferences _preferences;
  late String _account;
  List<ExpiryItem> _datedProducts = const [];
  bool _synced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final kitchen = KitchenScope.of(context);
    _account = '${kitchen.user.uid}/${kitchen.id}';
    _preferences = kitchen.preferences;
    _refreshReminders();
  }

  void _refreshReminders() {
    if (!_preferences.reminders) {
      LocalReminders.clear();
      return;
    }
    if (_synced) {
      LocalReminders.schedule(_account, _datedProducts, _preferences);
    }
  }

  void _updatePlan(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final items = <ExpiryItem>[];
    for (final document in snapshot.docs) {
      if (document.data()['status'] != 'active') continue;
      final product = _HomeProduct.fromMap(document.data());
      final date = product.expirationDate;
      if (date != null) {
        items.add((name: product.name, category: product.category, date: date));
      }
    }
    _datedProducts = items;
    _synced =
        !snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites;
    _refreshReminders();
  }

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _productsStream;
  Timer? _dateTimer;

  @override
  void initState() {
    super.initState();

    _productsStream = FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .collection('pantry_items')
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          _updatePlan(snapshot);
          return snapshot;
        });

    _dateTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _dateTimer?.cancel();
    super.dispose();
  }

  Future<void> _openPantry({bool onlyExpired = false}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantryScreen(
          householdId: widget.householdId,
          onlyExpired: onlyExpired,
        ),
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openAddProduct() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AddProductScreen(householdId: widget.householdId),
      ),
    );

    if (!mounted || saved != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Produkt został zapisany w spiżarni.')),
    );
  }

  int _daysUntil(DateTime date) {
    final now = DateTime.now();

    final today = DateTime.utc(now.year, now.month, now.day);
    final expiry = DateTime.utc(date.year, date.month, date.day);

    return expiry.difference(today).inDays;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: productHeader(
        context,
        const KitchenWordmark(),
        showBack: false,
        actions: [
          IconButton(
            tooltip: 'Powiadomienia',
            icon: Badge(
              isLabelVisible: Inbox.of(context).groups.isNotEmpty,
              child: const Icon(LucideIcons.bell),
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NotificationsScreen(products: _datedProducts),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Profil',
            icon: const Icon(LucideIcons.userRound),
            onPressed: () {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ProfileScreen(householdId: widget.householdId),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _productsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            final code = error is FirebaseException ? error.code : 'nieznany';

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Nie udało się odczytać produktów.\n\n'
                  'Sprawdź internet i reguły Firestore.\n'
                  'Kod błędu: $code',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final products = snapshot.data!.docs
              .where((document) {
                return document.data()['status'] == 'active';
              })
              .map((document) {
                return _HomeProduct.fromMap(document.data());
              })
              .toList();

          final soonCount = products.where((product) {
            final date = product.expirationDate;

            if (date == null) return false;

            final days = _daysUntil(date);

            return _preferences.isSoon(product.category, days);
          }).length;

          final expired = products.where((product) {
            final date = product.expirationDate;

            return date != null && _daysUntil(date) < 0;
          }).toList();

          final upcoming = homeProducts(
            products,
            now: DateTime.now(),
            windowDays: _preferences.previewDays,
            minimum: _preferences.previewSize,
            expirationOf: (product) => product.expirationDate,
          );

          return SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 700),
                      child: HomeDashboard(
                        productCount: upcoming.length,
                        previewSize: _preferences.previewSize,
                        productBuilder: (context, index) => _buildExpiringTile(
                          upcoming[index],
                          featured: index == 0,
                        ),
                        stats: _buildStatsRow(
                          total: products.length,
                          expiring: soonCount,
                          expired: expired.length,
                        ),
                        onEdit: () => _openPantry(),
                      ),
                    ),
                  ),
                ),
                AddProductBar(onPressed: _openAddProduct),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: AppNavBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          navigateToTab(
            context,
            householdId: widget.householdId,
            from: 0,
            to: index,
          );
        },
      ),
    );
  }

  Widget _buildStatsRow({
    required int total,
    required int expiring,
    required int expired,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(13) * 21;
        Widget stat(
          int value,
          String label, {
          required Color color,
          VoidCallback? onTap,
          bool warning = false,
        }) {
          final count = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (warning) ...[
                Icon(LucideIcons.triangleAlert, size: 17, color: color),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  '$value',
                  style: theme.textTheme.titleLarge!.copyWith(color: color),
                ),
              ),
            ],
          );
          final caption = Text(
            label,
            textAlign: stacked ? TextAlign.left : TextAlign.center,
            style: theme.textTheme.bodyMedium!.copyWith(
              fontSize: 13,
              color: colors.onSurfaceVariant,
            ),
          );
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  child: stacked
                      ? Row(
                          children: [
                            Expanded(flex: 2, child: caption),
                            const SizedBox(width: 8),
                            Flexible(child: count),
                          ],
                        )
                      : Column(
                          children: [count, const SizedBox(height: 3), caption],
                        ),
                ),
              ),
            ),
          );
        }

        final stats = [
          stat(
            expiring,
            'blisko terminu',
            color: expiring > 0 ? colors.tertiary : colors.onSurface,
          ),
          stat(
            total,
            'w spiżarni',
            color: colors.onSurface,
            onTap: () => _openPantry(),
          ),
          stat(
            expired,
            'po terminie',
            color: expired > 0 ? colors.error : colors.onSurface,
            warning: expired > 0,
            onTap: () => _openPantry(onlyExpired: true),
          ),
        ];
        if (stacked) return Column(children: stats);
        return Row(
          children: [
            for (int i = 0; i < stats.length; i++) ...[
              if (i != 0)
                const SizedBox(height: 36, child: VerticalDivider(width: 1)),
              Expanded(child: stats[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _buildExpiringTile(_HomeProduct product, {required bool featured}) {
    final days = _daysUntil(product.expirationDate!);
    return ProductTile(
      name: product.name,
      quantity: product.quantityLabel,
      category: product.category,
      imageUrl: product.imageUrl,
      date: product.expirationDate,
      days: days,
      isSoon: _preferences.isSoon(product.category, days),
      featured: featured,
    );
  }
}

class _HomeProduct {
  final String name;
  final String category;
  final num? quantity;
  final String unit;
  final DateTime? expirationDate;
  final String? imageUrl;

  const _HomeProduct({
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.expirationDate,
    required this.imageUrl,
  });

  factory _HomeProduct.fromMap(Map<String, dynamic> data) {
    final rawName = data['productName'];
    final category = data['category'];
    final rawQuantity = data['quantity'];
    final rawUnit = data['unit'];
    final rawDate = data['expirationDate'];

    return _HomeProduct(
      category: category is String ? category.trim() : 'Inne',
      name: rawName is String && rawName.trim().isNotEmpty
          ? rawName
          : 'Produkt bez nazwy',
      quantity: rawQuantity is num ? rawQuantity : null,
      unit: rawUnit is String ? rawUnit : '',
      expirationDate: rawDate is Timestamp ? rawDate.toDate() : null,
      imageUrl: _safeImageUrl(data),
    );
  }

  static String? _safeImageUrl(Map<String, dynamic> data) {
    if (data['imageSource'] != 'open_food_facts') return null;

    final value = data['imageUrl'];
    if (value is! String) return null;

    final url = value.trim();
    final uri = Uri.tryParse(url);

    if (url.length > 2048 ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'images.openfoodfacts.org' ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasQuery ||
        uri.hasFragment ||
        !uri.path.startsWith('/images/products/')) {
      return null;
    }

    return url;
  }

  String get quantityLabel {
    final value = quantity;

    if (value == null) return 'Nie podano ilości';

    final formatted = value
        .toString()
        .replaceFirst(RegExp(r'\.0$'), '')
        .replaceAll('.', ',');

    return '$formatted $unit'.trim();
  }
}
