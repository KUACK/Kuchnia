import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/product_lists.dart';
import '../widgets/kitchen_scope.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/product_actions.dart';
import '../widgets/product_header.dart';
import '../widgets/product_tile.dart';
import 'add_product_screen.dart';
import 'edit_product_screen.dart';
import 'product_details_screen.dart';
import '../navigation/app_navigation.dart';

class _PendingDelete {
  final DocumentReference<Map<String, dynamic>> reference;
  final Timer timer;

  const _PendingDelete(this.reference, this.timer);
}

class PantryScreen extends StatefulWidget {
  final String householdId;
  final bool onlyExpired;
  final bool showBackButton;

  const PantryScreen({
    super.key,
    required this.householdId,
    this.onlyExpired = false,
    this.showBackButton = true,
  });

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  static const _undoDuration = Duration(seconds: 5);

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _productsStream;
  Timer? _dateTimer;
  bool _isBusy = false;

  final Map<String, _PendingDelete> _pendingDeletes = {};
  String? _undoId;
  String _undoName = '';

  @override
  void initState() {
    super.initState();

    _productsStream = FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .collection('pantry_items')
        .snapshots();

    _dateTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _dateTimer?.cancel();

    for (final pending in _pendingDeletes.values) {
      pending.timer.cancel();
      pending.reference.delete().catchError((Object _) {});
    }

    _pendingDeletes.clear();

    super.dispose();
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

  Future<void> _openDetails(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ProductDetailsScreen(
          householdId: widget.householdId,
          productId: document.id,
        ),
      ),
    );

    if (!mounted || result != 'deleted') return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Produkt został usunięty ze spiżarni.')),
    );
  }

  Future<void> _openEdit(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => EditProductScreen(
          householdId: widget.householdId,
          productId: document.id,
          initialData: Map<String, dynamic>.from(document.data()),
        ),
      ),
    );

    if (!mounted) return;

    if (result == 'deleted') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Produkt został usunięty ze spiżarni.')),
      );
    } else if (result == 'updated') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Zmiany produktu zostały zapisane.')),
      );
    }
  }

  void _deleteProduct(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final id = document.id;

    if (_pendingDeletes.containsKey(id)) return;

    final name = _text(document.data()['productName'], 'Produkt bez nazwy');

    final timer = Timer(_undoDuration, () {
      _commitDelete(id);
    });

    setState(() {
      _pendingDeletes[id] = _PendingDelete(document.reference, timer);
      _undoId = id;
      _undoName = name;
    });
  }

  void _undoDelete(String id) {
    final pending = _pendingDeletes[id];

    if (pending == null) return;

    pending.timer.cancel();

    setState(() {
      _pendingDeletes.remove(id);

      if (_undoId == id) {
        _undoId = null;
      }
    });
  }

  Future<void> _commitDelete(String id) async {
    final pending = _pendingDeletes[id];

    if (pending == null) return;

    if (mounted && _undoId == id) {
      setState(() {
        _undoId = null;
      });
    }

    try {
      await pending.reference.delete();

      if (!mounted) return;

      setState(() {
        _pendingDeletes.remove(id);
      });
    } on FirebaseException catch (error) {
      if (!mounted) return;

      setState(() {
        _pendingDeletes.remove(id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Nie udało się usunąć produktu. Kod: ${error.code}'),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _pendingDeletes.remove(id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nie udało się usunąć produktu. Spróbuj ponownie.'),
        ),
      );
    }
  }

  Future<bool> _handleSwipe(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
    DismissDirection direction,
  ) async {
    if (_isBusy) return false;

    _isBusy = true;

    try {
      if (direction == DismissDirection.endToStart) {
        _deleteProduct(document);
      } else if (direction == DismissDirection.startToEnd) {
        await _openEdit(document);
      }
    } finally {
      _isBusy = false;
    }

    return false;
  }

  void _onNavTap(int index) {
    navigateToTab(context, householdId: widget.householdId, from: 1, to: index);
  }

  DateTime? _expirationDate(Map<String, dynamic> data) {
    final value = data['expirationDate'];

    return value is Timestamp ? value.toDate() : null;
  }

  String _formatQuantity(dynamic value) {
    if (value is! num || !value.isFinite) return '—';

    return value
        .toString()
        .replaceFirst(RegExp(r'\.0$'), '')
        .replaceAll('.', ',');
  }

  String _text(dynamic value, String fallback) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    return fallback;
  }

  int _daysUntil(DateTime date) {
    final now = DateTime.now();

    final today = DateTime.utc(now.year, now.month, now.day);
    final expiry = DateTime.utc(date.year, date.month, date.day);

    return expiry.difference(today).inDays;
  }

  String _quantityLabel(Map<String, dynamic> data) {
    final unit = _text(data['unit'], '');
    final size = data['packageSize'];
    final count = data['packageCount'];

    final hasPackaging =
        size is num &&
        count is num &&
        size.isFinite &&
        count.isFinite &&
        size > 0 &&
        count > 0 &&
        count % 1 == 0;

    if (hasPackaging) {
      return '${_formatQuantity(count)} × '
          '${_formatQuantity(size)} $unit';
    }

    return '${_formatQuantity(data['quantity'])} $unit'.trim();
  }

  String? _imageUrl(Map<String, dynamic> data) {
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

  Widget _swipeBackground({
    required Color color,
    required Color foreground,
    required IconData icon,
    required String label,
    required Alignment alignment,
  }) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      color: color,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProduct(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final colors = Theme.of(context).colorScheme;

    final name = _text(data['productName'], 'Produkt bez nazwy');
    final category = _text(data['category'], 'Inne');
    final date = _expirationDate(data);

    final days = date == null ? null : _daysUntil(date);

    return Dismissible(
      key: ValueKey(document.id),
      direction: DismissDirection.horizontal,
      background: _swipeBackground(
        color: colors.primary,
        foreground: colors.onPrimary,
        icon: LucideIcons.pencil,
        label: 'Edytuj',
        alignment: Alignment.centerLeft,
      ),
      secondaryBackground: _swipeBackground(
        color: colors.error,
        foreground: colors.onError,
        icon: LucideIcons.trash2,
        label: 'Usuń',
        alignment: Alignment.centerRight,
      ),
      confirmDismiss: (direction) => _handleSwipe(document, direction),
      child: ProductTile(
        dense: true,
        name: name,
        category: category,
        imageUrl: _imageUrl(data),
        quantity: _quantityLabel(data),
        date: date,
        days: days,
        isSoon: KitchenScope.of(context).preferences.isSoon(category, days),
        onTap: () => _openDetails(document),
      ),
    );
  }

  Widget _buildUndoBar() {
    final id = _undoId;

    if (id == null) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Material(
        color: colors.inverseSurface,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Usunięto: $_undoName',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.onInverseSurface),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _undoDelete(id),
                style: TextButton.styleFrom(
                  foregroundColor: colors.inversePrimary,
                ),
                child: const Text('Cofnij'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.onlyExpired
                  ? Icons.event_available_outlined
                  : Icons.kitchen_outlined,
              size: 72,
              color: colors.primary,
            ),
            const SizedBox(height: 20),
            Text(
              widget.onlyExpired
                  ? 'Brak produktów po terminie'
                  : 'Twoja spiżarnia jest jeszcze pusta',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              widget.onlyExpired
                  ? 'Nie masz produktów po zapisanym terminie ważności.'
                  : 'Dodaj pierwszy produkt, skanując kod '
                        'lub uzupełniając formularz ręcznie.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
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

        final products = snapshot.data!.docs.where((document) {
          if (_pendingDeletes.containsKey(document.id)) return false;

          final data = document.data();

          if (data['status'] != 'active') return false;
          if (!widget.onlyExpired) return true;

          final date = _expirationDate(data);

          return date != null && _daysUntil(date) < 0;
        }).toList();

        if (products.isEmpty) {
          return Center(
            child: SingleChildScrollView(child: _buildEmptyState()),
          );
        }

        final grouped = KitchenScope.of(context).preferences.groupCategories;
        final groups = pantryGroups(
          products,
          expirationOf: (document) => _expirationDate(document.data()),
          categoryOf: (document) => grouped
              ? _text(document.data()['category'], 'Inne')
              : 'Wszystkie produkty',
          idOf: (document) => document.id,
        );
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Text(
                      grouped
                          ? 'Pozycje: ${products.length} · kategorie według terminu'
                          : 'Pozycje: ${products.length} · od najbliższego terminu',
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final group in groups.entries) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(2, 8, 2, 4),
                        child: Semantics(
                          header: true,
                          child: Text(
                            group.key,
                            style: theme.textTheme.titleMedium!.copyWith(
                              fontSize: 14,
                              height: 1.15,
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SliverList.builder(
                      itemCount: group.value.length,
                      itemBuilder: (context, index) {
                        final last = index == group.value.length - 1;
                        const radius = Radius.circular(20);
                        return ClipRRect(
                          borderRadius: BorderRadius.vertical(
                            top: index == 0 ? radius : Radius.zero,
                            bottom: last ? radius : Radius.zero,
                          ),
                          child: ColoredBox(
                            color: colors.surfaceContainerLow,
                            child: Column(
                              children: [
                                _buildProduct(group.value[index]),
                                if (!last)
                                  const Divider(indent: 66, endIndent: 12),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 8)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: productHeader(
        context,
        Text(widget.onlyExpired ? 'Produkty po terminie' : 'Spiżarnia'),
        showBack: widget.showBackButton,
      ),
      bottomNavigationBar: widget.onlyExpired
          ? null
          : AppNavBar(selectedIndex: 1, onDestinationSelected: _onNavTap),
      body: SafeArea(
        child: Column(
          children: [
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: _buildUndoBar(),
            ),
            Expanded(child: _buildList()),
            AddProductBar(onPressed: _openAddProduct),
          ],
        ),
      ),
    );
  }
}
