import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/shopping_activity.dart';
import '../services/households.dart';
import 'kitchen_scope.dart';

class ShoppingInbox extends StatefulWidget {
  const ShoppingInbox({
    super.key,
    required this.child,
    required this.messenger,
  });
  final Widget child;
  final GlobalKey<ScaffoldMessengerState> messenger;

  @override
  State<ShoppingInbox> createState() => _ShoppingInboxState();
}

class Inbox extends InheritedWidget {
  const Inbox({
    super.key,
    required super.child,
    required this.groups,
    required this.latest,
    required this.failed,
  });
  final List<List<ShoppingAddition>> groups;
  final Timestamp? latest;
  final bool failed;

  static Inbox of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Inbox>()!;

  @override
  bool updateShouldNotify(Inbox oldWidget) =>
      groups != oldWidget.groups || failed != oldWidget.failed;
}

class _ShoppingInboxState extends State<ShoppingInbox> {
  StreamSubscription<QuerySnapshot<Data>>? _subscription;
  List<List<ShoppingAddition>> _groups = [];
  Timestamp? _cursor;
  Timestamp? _latest;
  Timer? _timer;
  bool _failed = false;
  bool _enabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final kitchen = KitchenScope.of(context);
    final enabled = kitchen.preferences.shopping;
    final readAt = kitchen.profile['shoppingReadAt'];
    final cursor = readAt is Timestamp ? readAt : null;
    if (_enabled == enabled && cursor == _cursor) return;
    _timer?.cancel();
    _subscription?.cancel();
    _cursor = cursor;
    _enabled = enabled;
    _failed = false;
    _groups = [];
    _latest = null;
    if (!enabled) return;
    Query<Data> query = kitchen.service
        .home(kitchen.id)
        .collection('shopping_items')
        .orderBy('lastAddedAt');
    if (cursor != null) query = query.startAfter([cursor]);
    var first = true;
    _subscription = query.snapshots(includeMetadataChanges: true).listen((
      snapshot,
    ) {
      final additions = <ShoppingAddition>[];
      Timestamp? newest;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final at = data['lastAddedAt'];
        final actor = data['lastAddedBy'];
        final name = data['name'];
        if (at is! Timestamp ||
            actor is! String ||
            actor == kitchen.user.uid ||
            name is! String ||
            data['bought'] == true) {
          continue;
        }
        additions.add((name: name, actor: actor, at: at.toDate()));
        newest = at;
      }
      final previous = _latest;
      setState(() {
        _latest = newest;
        _groups = shoppingGroups(additions, kitchen.user.uid);
      });
      if (snapshot.metadata.isFromCache) return;
      if (newest != null &&
          (first || previous == null || newest.compareTo(previous) > 0) &&
          !(_timer?.isActive ?? false)) {
        _timer = Timer(
          first ? const Duration(seconds: 1) : const Duration(minutes: 2),
          _notify,
        );
      }
      first = false;
    }, onError: (Object _) => setState(() => _failed = true));
  }

  void _notify() {
    if (!mounted || _groups.isEmpty) return;
    final kitchen = KitchenScope.of(context);
    final group = _groups.first;
    final items = group.map((item) => item.name).take(3).join(', ');
    final extra = group.length > 3 ? ' i jeszcze ${group.length - 3}' : '';
    widget.messenger.currentState?.showSnackBar(
      SnackBar(
        content: Text(
          'Zakupy · ${kitchen.memberName(group.first.actor)}\n$items$extra',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Inbox(
    groups: _groups,
    latest: _latest,
    failed: _failed,
    child: widget.child,
  );
}
