import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef Data = Map<String, dynamic>;

class Households {
  Households(this.user);

  final User user;
  late final _db = FirebaseFirestore.instance;
  DocumentReference<Data> get profile => _db.collection('users').doc(user.uid);
  DocumentReference<Data> home(String id) =>
      _db.collection('households').doc(id);
  CollectionReference<Data> get _invites => _db.collection('invitations');

  Future<void> create(String name) {
    final house = _db.collection('households').doc();
    final display = user.displayName ?? '';
    final batch = _db.batch();
    batch.set(house, {
      'name': name,
      'ownerId': user.uid,
      'memberIds': [user.uid],
      'memberNames': {user.uid: display},
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(profile, {
      'email': user.email,
      'displayName': display,
      'householdId': house.id,
      'shoppingReadAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return batch.commit();
  }

  Future<void> changeName(String id, String name) async {
    final batch = _db.batch();
    batch.update(profile, {'displayName': name});
    batch.update(home(id), {'memberNames.${user.uid}': name});
    await batch.commit();
    await user.updateDisplayName(name);
  }

  Future<void> invite(String id, {bool cancel = false}) async {
    // Auto-generated 20-character ID. Only one invitation can be active.
    final invite = _invites.doc();
    await _db.runTransaction((tx) async {
      final ref = home(id);
      final previous = (await tx.get(ref)).data()?['inviteCode'];
      if (previous is String) tx.delete(_invites.doc(previous));
      if (!cancel) {
        tx.set(invite, {
          'householdId': id,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      tx.update(ref, {
        'inviteCode': cancel ? null : invite.id,
        'inviteAt': cancel ? null : FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> join(String code, {String? personalHome}) async {
    if (!RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(code)) {
      throw const FormatException('Niepoprawny kod zaproszenia.');
    }
    final invitation = _invites.doc(code);
    final data = (await invitation.get(
      const GetOptions(source: Source.server),
    )).data();
    final id = data?['householdId'];
    if (id is! String || id == personalHome) {
      throw const FormatException(
        'Zaproszenie jest nieaktualne lub dotyczy Twojego domu.',
      );
    }
    final display = user.displayName ?? '';
    final batch = _db.batch();
    // Joining does not require read access to someone else's home.
    batch.update(home(id), {
      'memberIds': FieldValue.arrayUnion([user.uid]),
      'memberNames.${user.uid}': display,
      'inviteCode': null,
      'inviteAt': null,
    });
    batch.set(profile, {
      'email': user.email,
      'displayName': display,
      'householdId': id,
      'joinedWith': code,
      'personalHome': personalHome,
      'shoppingReadAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (personalHome != null) {
      // Keep a solo owner's original pantry intact and disable old invitations.
      final previous = (await home(personalHome).get()).data()?['inviteCode'];
      if (previous is String) batch.delete(_invites.doc(previous));
      batch.update(home(personalHome), {
        'inviteCode': null,
        'inviteAt': null,
        'paused': true,
      });
    }
    batch.delete(invitation);
    await batch.commit();
  }

  Future<void> transfer(String id, String target) => _db.runTransaction((
    tx,
  ) async {
    final ref = home(id);
    final previous = (await tx.get(ref)).data()?['inviteCode'];
    if (previous is String) tx.delete(_invites.doc(previous));
    tx.update(ref, {'ownerId': target, 'inviteCode': null, 'inviteAt': null});
  });

  Future<void> remove(String id, String target) {
    final batch = _db.batch();
    batch.update(home(id), {
      'memberIds': FieldValue.arrayRemove([target]),
      'memberNames.$target': FieldValue.delete(),
    });
    // The owner cannot read the departing member's private settings.
    batch.update(_db.collection('users').doc(target), {'householdId': null});
    return batch.commit();
  }

  Future<void> restore(String id) {
    final batch = _db.batch();
    batch.update(profile, {
      'householdId': id,
      'personalHome': null,
      'shoppingReadAt': FieldValue.serverTimestamp(),
    });
    batch.update(home(id), {'paused': false});
    return batch.commit();
  }
}
