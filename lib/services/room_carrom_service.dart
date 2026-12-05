import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../games/room_carrom_game.dart';

typedef CarromData = Map<String, dynamic>;

class RoomCarromService {
  RoomCarromService(this.roomId);
  final String roomId;
  final _db = FirebaseFirestore.instance;
  static const slots = ['s0', 's1', 's2', 's3'];

  DocumentReference<CarromData> get table =>
      _db.collection('rooms').doc(roomId).collection('carrom').doc('live');
  Stream<DocumentSnapshot<CarromData>> watch() => table.snapshots();
  String? get uid => FirebaseAuth.instance.currentUser?.uid;

  static List<String> players(CarromData data) {
    final seats = data['seats'] as Map;
    return [
      for (final slot in slots)
        if (seats[slot] is String && seats[slot] != '') seats[slot] as String,
    ];
  }

  static bool available(CarromData? data) {
    final time = data?['updatedAt'];
    return data != null &&
        data['phase'] != 'closed' &&
        (time is! Timestamp ||
            DateTime.now().difference(time.toDate()) <
                const Duration(minutes: 10));
  }

  Future<void> open() async {
    final actor = uid;
    if (actor == null) throw StateError('سجّل الدخول أولاً.');
    final id = table.parent.doc().id;
    await _db.runTransaction((tx) async {
      final data = (await tx.get(table)).data();
      if (available(data)) return;
      tx.set(table, {
        'id': id,
        'owner': actor,
        'phase': 'lobby',
        'seats': {for (final key in slots) key: ''},
        'shots': <Map<String, int>>[],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> seat(String id, String slot, {required bool join}) =>
      _change(id, (data, actor) {
        if (data['phase'] != 'lobby') return null;
        final seats = Map<String, dynamic>.from(data['seats'] as Map);
        if (join
            ? seats[slot] != '' || seats.containsValue(actor)
            : seats[slot] != actor) {
          return null;
        }
        seats[slot] = join ? actor : '';
        return {'seats': seats};
      });

  Future<void> start(String id) => _change(id, (data, actor) {
    final seated = players(data);
    return data['phase'] == 'lobby' &&
            seated.length >= 2 &&
            seated.contains(actor)
        ? {'phase': 'playing'}
        : null;
  });

  Future<void> close(String id) =>
      _change(id, (_, actor) => {'phase': 'closed'});

  Future<void> shoot(String id, int index, CarromShot shot) =>
      _change(id, (data, actor) {
        final shots = List<dynamic>.from(data['shots'] as List);
        final seated = players(data);
        if (data['phase'] != 'playing' ||
            shots.length != index ||
            index >= RoomCarromGame.maxShots ||
            !seated.contains(actor) ||
            (!shot.skipped && seated[index % seated.length] != actor)) {
          return null;
        }
        return {
          'shots': [...shots, shot.toMap()],
        };
      });

  Future<void> _change(
    String id,
    CarromData? Function(CarromData data, String actor) change,
  ) async {
    final actor = uid;
    if (actor == null) throw StateError('سجّل الدخول أولاً.');
    await _db.runTransaction((tx) async {
      final data = (await tx.get(table)).data();
      if (data == null || data['id'] != id || !available(data)) return;
      final updates = change(data, actor);
      if (updates != null) {
        tx.update(table, {
          ...updates,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }
}
