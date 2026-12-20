import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../navigation/app_navigation.dart';
import '../widgets/app_nav_bar.dart';

const List<String> _categories = [
  'Nabiał',
  'Mięso i ryby',
  'Warzywa',
  'Owoce',
  'Pieczywo',
  'Produkty suche',
  'Napoje',
  'Inne',
];

const Map<String, String> _diacritics = {
  'ą': 'a',
  'ć': 'c',
  'ę': 'e',
  'ł': 'l',
  'ń': 'n',
  'ó': 'o',
  'ś': 's',
  'ź': 'z',
  'ż': 'z',
};

const Map<String, List<String>> _keywords = {
  'Mięso i ryby': [
    'mieso',
    'mielon',
    'kurczak',
    'schab',
    'szynk',
    'kielbas',
    'parowk',
    'serdelk',
    'wolowin',
    'wieprzow',
    'indyk',
    'ryba',
    'ryby',
    'losos',
    'dorsz',
    'tunczyk',
    'boczek',
    'wedlin',
    'filet',
    'karkowk',
    'poledwic',
  ],
  'Nabiał': [
    'mleko',
    'ser',
    'jogurt',
    'kefir',
    'maslo',
    'smietan',
    'twarog',
    'jajk',
    'jaja',
    'margaryn',
    'maslank',
    'mozzarell',
    'feta',
  ],
  'Warzywa': [
    'marchew',
    'ziemniak',
    'cebul',
    'pomidor',
    'ogorek',
    'papryk',
    'salat',
    'czosnek',
    'brokul',
    'kapust',
    'szpinak',
    'cukini',
    'seler',
    'burak',
    'pietruszk',
    'rzodkiew',
    'kalafior',
  ],
  'Owoce': [
    'jablk',
    'banan',
    'pomarancz',
    'cytryn',
    'truskawk',
    'winogron',
    'gruszk',
    'malin',
    'borowk',
    'awokado',
    'mandarynk',
    'kiwi',
    'sliwk',
    'wisni',
    'czeresni',
    'arbuz',
    'brzoskwin',
  ],
  'Pieczywo': [
    'chleb',
    'bulk',
    'bagiet',
    'rogal',
    'drozdzowk',
    'tost',
    'pieczyw',
    'chalk',
    'precel',
  ],
  'Produkty suche': [
    'makaron',
    'ryz',
    'kasza',
    'maka',
    'cukier',
    'sol',
    'platki',
    'olej',
    'oliwa',
    'herbat',
    'kawa',
    'fasol',
    'soczewic',
    'przypraw',
    'orzech',
    'musli',
  ],
  'Napoje': [
    'woda',
    'sok',
    'cola',
    'piwo',
    'wino',
    'napoj',
    'lemoniad',
    'mineraln',
    'energety',
  ],
};

String _normalize(String text) {
  final lower = text.toLowerCase();
  final buffer = StringBuffer();

  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_diacritics[char] ?? char);
  }

  return buffer.toString();
}

String? _guessCategory(String name) {
  final normalized = _normalize(name);

  for (final entry in _keywords.entries) {
    for (final keyword in entry.value) {
      if (normalized.contains(keyword)) return entry.key;
    }
  }

  return null;
}

IconData _categoryIcon(String category) {
  return switch (category) {
    'Nabiał' => Icons.egg_alt_outlined,
    'Mięso i ryby' => Icons.set_meal_outlined,
    'Warzywa' => Icons.eco_outlined,
    'Owoce' => Icons.apple_outlined,
    'Pieczywo' => Icons.bakery_dining_outlined,
    'Produkty suche' => Icons.grain_outlined,
    'Napoje' => Icons.local_drink_outlined,
    _ => Icons.inventory_2_outlined,
  };
}

class _PendingDelete {
  final DocumentReference<Map<String, dynamic>> reference;
  final Timer timer;

  const _PendingDelete(this.reference, this.timer);
}

class _ItemEdit {
  final String name;
  final String quantity;
  final String category;

  const _ItemEdit({
    required this.name,
    required this.quantity,
    required this.category,
  });
}

class ShoppingListScreen extends StatefulWidget {
  final String householdId;

  const ShoppingListScreen({super.key, required this.householdId});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  static const _undoDuration = Duration(seconds: 5);

  late final CollectionReference<Map<String, dynamic>> _collection;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream;

  final TextEditingController _addController = TextEditingController();
  final FocusNode _addFocus = FocusNode();

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _docs = const [];
  bool _showBought = false;
  bool _isBusy = false;
  bool _isAsking = false;

  final Map<String, _PendingDelete> _pendingDeletes = {};
  String? _undoId;
  String _undoName = '';

  @override
  void initState() {
    super.initState();

    _collection = FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .collection('shopping_items');

    _stream = _collection.snapshots();
  }

  @override
  void dispose() {
    for (final pending in _pendingDeletes.values) {
      pending.timer.cancel();
      pending.reference.delete().catchError((Object _) {});
    }

    _pendingDeletes.clear();
    _addController.dispose();
    _addFocus.dispose();

    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _showWriteError(Object error) {
    final code = error is FirebaseException ? error.code : 'nieznany';

    _showMessage('Nie udało się zapisać zmiany. Kod: $code');
  }

  String _text(dynamic value, String fallback) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    return fallback;
  }

  int _createdMillis(Map<String, dynamic> data) {
    final value = data['createdAt'];

    return value is Timestamp ? value.millisecondsSinceEpoch : 9007199254740991;
  }

  Future<String?> _askCategory(String name) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Kategoria dla „$name”'),
          content: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final category in _categories)
                ActionChip(
                  avatar: Icon(_categoryIcon(category), size: 18),
                  label: Text(category),
                  onPressed: () => Navigator.of(dialogContext).pop(category),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Anuluj'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addItem() async {
    if (_isAsking) return;

    final name = _addController.text.trim();

    if (name.isEmpty) return;

    if (name.length > 80) {
      _showMessage('Nazwa może mieć maksymalnie 80 znaków.');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Sesja wygasła. Zaloguj się ponownie.');
      return;
    }

    final normalizedName = _normalize(name);

    for (final doc in _docs) {
      if (_pendingDeletes.containsKey(doc.id)) continue;

      final existingName = _normalize(_text(doc.data()['name'], ''));

      if (existingName != normalizedName) continue;

      if (doc.data()['bought'] == true) {
        _setBought(doc, false, addedBy: user.uid);
      } else {
        _showMessage('Już jest na liście: $name');
      }

      _addController.clear();
      _addFocus.requestFocus();

      return;
    }

    var category = _guessCategory(name);

    if (category == null) {
      _isAsking = true;

      try {
        category = await _askCategory(name);
      } finally {
        _isAsking = false;
      }

      if (!mounted) return;

      if (category == null) {
        _addFocus.requestFocus();
        return;
      }
    }

    _collection
        .add({
          'name': name,
          'category': category,
          'bought': false,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'createdBy': user.uid,
          'lastAddedBy': user.uid,
          'lastAddedAt': FieldValue.serverTimestamp(),
        })
        .then((_) {}, onError: _showWriteError);

    _addController.clear();
    _addFocus.requestFocus();
  }

  void _setBought(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool bought, {
    String? addedBy,
  }) {
    doc.reference
        .update({
          'bought': bought,
          'updatedAt': FieldValue.serverTimestamp(),
          // Explicit re-additions count. Merely undoing a checkmark does not.
          if (addedBy != null) ...{
            'lastAddedBy': addedBy,
            'lastAddedAt': FieldValue.serverTimestamp(),
          } else if (bought) ...{
            'lastAddedBy': FieldValue.delete(),
            'lastAddedAt': FieldValue.delete(),
          },
        })
        .then((_) {}, onError: _showWriteError);
  }

  Future<void> _editItem(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = doc.data();
    final rawCategory = data['category'];

    final result = await showDialog<_ItemEdit>(
      context: context,
      builder: (_) {
        return _EditItemDialog(
          name: _text(data['name'], ''),
          quantity: _text(data['quantity'], ''),
          category: _categories.contains(rawCategory)
              ? rawCategory as String
              : 'Inne',
        );
      },
    );

    if (!mounted || result == null) return;

    doc.reference
        .update({
          'name': result.name,
          'category': result.category,
          'quantity': result.quantity.isEmpty
              ? FieldValue.delete()
              : result.quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .then((_) {}, onError: _showWriteError);
  }

  void _deleteItem(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final id = doc.id;

    if (_pendingDeletes.containsKey(id)) return;

    final name = _text(doc.data()['name'], 'Pozycja');

    final timer = Timer(_undoDuration, () {
      _commitDelete(id);
    });

    setState(() {
      _pendingDeletes[id] = _PendingDelete(doc.reference, timer);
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
    } catch (error) {
      _showWriteError(error);
    }

    if (!mounted) return;

    setState(() {
      _pendingDeletes.remove(id);
    });
  }

  Future<void> _clearBought(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> bought,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Wyczyścić kupione?'),
          content: Text(
            'Usunięcie ${bought.length} kupionych pozycji jest trwałe '
            'i dotyczy wszystkich domowników.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Anuluj'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Wyczyść'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    final batch = FirebaseFirestore.instance.batch();

    for (final doc in bought) {
      batch.delete(doc.reference);
    }

    batch.commit().then((_) {}, onError: _showWriteError);
  }

  Future<bool> _handleSwipe(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    if (_isBusy) return false;

    _isBusy = true;

    try {
      _deleteItem(doc);
    } finally {
      _isBusy = false;
    }

    return false;
  }

  Widget _swipeBackground(Alignment alignment) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      color: Colors.red.shade600,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.delete_outline, color: Colors.white),
          SizedBox(width: 8),
          Text(
            'Usuń',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemRow(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    required bool bought,
  }) {
    final colors = Theme.of(context).colorScheme;
    final data = doc.data();
    final name = _text(data['name'], 'Pozycja');
    final quantity = _text(data['quantity'], '');

    return Dismissible(
      key: ValueKey(doc.id),
      direction: DismissDirection.horizontal,
      background: _swipeBackground(Alignment.centerLeft),
      secondaryBackground: _swipeBackground(Alignment.centerRight),
      confirmDismiss: (direction) => _handleSwipe(doc),
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: InkWell(
          onTap: () => _editItem(doc),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Checkbox(
                  value: bought,
                  shape: const CircleBorder(),
                  onChanged: (value) => _setBought(doc, value ?? false),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      decoration: bought ? TextDecoration.lineThrough : null,
                      color: bought ? colors.onSurfaceVariant : null,
                    ),
                  ),
                ),
                if (quantity.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    quantity,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupHeader(String category, int count) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
      child: Row(
        children: [
          Icon(_categoryIcon(category), size: 18, color: colors.primary),
          const SizedBox(width: 8),
          Text(
            '$category · $count',
            style: TextStyle(
              color: colors.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoughtHeader(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> bought,
  ) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () {
        setState(() {
          _showBought = !_showBought;
        });
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(
              _showBought ? Icons.expand_less : Icons.expand_more,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Kupione (${bought.length})',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _clearBought(bought),
              child: const Text('Wyczyść'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: TextField(
        controller: _addController,
        focusNode: _addFocus,
        maxLength: 80,
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: (_) => _addItem(),
        decoration: InputDecoration(
          hintText: 'Dodaj do listy…',
          counterText: '',
          prefixIcon: const Icon(Icons.add),
          suffixIcon: IconButton(
            tooltip: 'Dodaj',
            icon: const Icon(Icons.arrow_upward),
            onPressed: _addItem,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildUndoBar() {
    final id = _undoId;

    if (id == null) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Material(
        color: colors.inverseSurface,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 4),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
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
            Icon(Icons.shopping_cart_outlined, size: 72, color: colors.primary),
            const SizedBox(height: 16),
            Text(
              'Lista zakupów jest pusta',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Wpisz pierwszą pozycję w polu powyżej.',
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
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          final code = error is FirebaseException ? error.code : 'nieznany';

          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Nie udało się odczytać listy.\n\n'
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

        _docs = snapshot.data!.docs;

        final visible = _docs
            .where((doc) => !_pendingDeletes.containsKey(doc.id))
            .toList();

        final active = visible
            .where((doc) => doc.data()['bought'] != true)
            .toList();

        final bought = visible
            .where((doc) => doc.data()['bought'] == true)
            .toList();

        if (visible.isEmpty) {
          return _buildEmptyState();
        }

        int byCreated(
          QueryDocumentSnapshot<Map<String, dynamic>> a,
          QueryDocumentSnapshot<Map<String, dynamic>> b,
        ) {
          final result = _createdMillis(
            a.data(),
          ).compareTo(_createdMillis(b.data()));

          return result != 0 ? result : a.id.compareTo(b.id);
        }

        final groups =
            <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{
              for (final category in _categories) category: [],
            };

        for (final doc in active) {
          final raw = doc.data()['category'];
          final category = _categories.contains(raw) ? raw as String : 'Inne';

          groups[category]!.add(doc);
        }

        bought.sort(byCreated);

        final children = <Widget>[];

        for (final category in _categories) {
          final items = groups[category]!;

          if (items.isEmpty) continue;

          items.sort(byCreated);

          children.add(_buildGroupHeader(category, items.length));

          for (final doc in items) {
            children.add(_buildItemRow(doc, bought: false));
          }
        }

        if (bought.isNotEmpty) {
          children.add(const SizedBox(height: 8));
          children.add(_buildBoughtHeader(bought));

          if (_showBought) {
            for (final doc in bought) {
              children.add(_buildItemRow(doc, bought: true));
            }
          }
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: children,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lista zakupów')),
      bottomNavigationBar: AppNavBar(
        selectedIndex: 2,
        onDestinationSelected: (index) {
          navigateToTab(
            context,
            householdId: widget.householdId,
            from: 2,
            to: index,
          );
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildAddField(),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: _buildUndoBar(),
            ),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }
}

class _EditItemDialog extends StatefulWidget {
  final String name;
  final String quantity;
  final String category;

  const _EditItemDialog({
    required this.name,
    required this.quantity,
    required this.category,
  });

  @override
  State<_EditItemDialog> createState() => _EditItemDialogState();
}

class _EditItemDialogState extends State<_EditItemDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late String _category;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.name);
    _quantityController = TextEditingController(text: widget.quantity);
    _category = widget.category;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    Navigator.of(context).pop(
      _ItemEdit(
        name: _nameController.text.trim(),
        quantity: _quantityController.text.trim(),
        category: _category,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edytuj pozycję'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                maxLength: 80,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nazwa'),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Wpisz nazwę.';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _quantityController,
                maxLength: 30,
                decoration: const InputDecoration(
                  labelText: 'Ilość (opcjonalnie)',
                  hintText: 'np. 2 l',
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kategoria'),
                items: _categories.map((category) {
                  return DropdownMenuItem<String>(
                    value: category,
                    child: Text(category),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _category = value;
                  });
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Anuluj'),
        ),
        FilledButton(onPressed: _save, child: const Text('Zapisz')),
      ],
    );
  }
}
