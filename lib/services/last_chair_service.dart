import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef ChairData = Map<String, dynamic>;

class LastChairService {
  LastChairService(this.roomId);

  final String roomId;
  final _db = FirebaseFirestore.instance;

  DocumentReference<ChairData> get global =>
      _db.collection('appConfig').doc('lastChair');
  CollectionReference<ChairData> get assignments =>
      _db.collection('lastChairRooms');
  DocumentReference<ChairData> get assignment => assignments.doc(roomId);
  DocumentReference<ChairData> get state => _db
      .collection('rooms')
      .doc(roomId)
      .collection('lastChair')
      .doc('current');

  String get _id => _db.collection('lastChairRooms').doc().id;
  String get uid => FirebaseAuth.instance.currentUser!.uid;

  Future<void> setGlobal(bool enabled) =>
      global.set({'enabled': enabled, 'revision': _id});

  Future<void> assign(bool enabled, String name) => assignment.set({
    'enabled': enabled,
    'revision': _id,
    'name': name.length <= 100 ? name : name.substring(0, 100),
  });

  Stream<QuerySnapshot<ChairData>> publicRooms() => _db
      .collection('rooms')
      .where('visibility', isEqualTo: 'public')
      .snapshots();

  DocumentReference<ChairData> _ballot(String turn) =>
      state.collection('ballots').doc('${turn}_$uid');

  Future<void> start({
    required String globalRevision,
    required String roomRevision,
    required String prompt,
  }) async {
    final host = uid;
    final turn = _id;
    await _db.runTransaction((tx) async {
      final data = (await tx.get(state)).data();
      final hasGame =
          data != null &&
          data['globalRevision'] == globalRevision &&
          data['roomRevision'] == roomRevision;
      var contestant = host;
      var queue = <String>[];
      if (hasGame) {
        if (data['phase'] != 'result') return;
        contestant = data['contestant'] as String;
        queue = List<String>.from(data['queue'] as List);
        if ((data['change'] as int) > (data['keep'] as int)) {
          if (queue.isEmpty) return;
          contestant = queue.removeAt(0);
        }
      }
      tx.set(state, {
        'globalRevision': globalRevision,
        'roomRevision': roomRevision,
        'turn': turn,
        'contestant': contestant,
        'queue': queue,
        'phase': 'speaking',
        'startedAt': FieldValue.serverTimestamp(),
        'prompt': prompt,
        'keep': 0,
        'change': 0,
      });
    });
  }

  Future<void> queue(bool join) => state.update({
    'queue': join
        ? FieldValue.arrayUnion([uid])
        : FieldValue.arrayRemove([uid]),
  });

  Future<void> advance(String turn, String phase) =>
      _db.runTransaction((tx) async {
        final data = (await tx.get(state)).data();
        if (data?['turn'] != turn || data?['phase'] != phase) return;
        tx.update(state, {
          'phase': phase == 'speaking' ? 'voting' : 'result',
          'startedAt': FieldValue.serverTimestamp(),
        });
      });

  Future<void> vote(String turn, String choice) async {
    final batch = _db.batch();
    batch.set(_ballot(turn), {'choice': choice});
    batch.update(state, {choice: FieldValue.increment(1)});
    await batch.commit();
  }
}
