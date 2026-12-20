import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../games/candy_battle.dart';
import '../games/room_carrom_game.dart';
import '../games/room_game_round.dart';

typedef RoomGameData = Map<String, dynamic>;

class RoomGameService {
  RoomGameService(this.roomId, this.game);
  final String roomId;
  final RoomGame game;
  final _db = FirebaseFirestore.instance;
  static const slots = ['s0', 's1', 's2', 's3'];

  DocumentReference<RoomGameData> get table => _db
      .collection('rooms')
      .doc(roomId)
      .collection(game == RoomGame.carrom ? 'carrom' : 'roomGames')
      .doc(game == RoomGame.carrom ? 'live' : game.name);

  Stream<DocumentSnapshot<RoomGameData>> watch() => table.snapshots();
  String? get uid => FirebaseAuth.instance.currentUser?.uid;

  static List<String> players(RoomGameData data) {
    final seats = data['seats'] as Map;
    return [
      for (final slot in slots)
        if (seats[slot] is String && seats[slot] != '') seats[slot] as String,
    ];
  }

  static bool isCandyBattle(RoomGameData? data) =>
      data?['battle'] == CandyBattle.roomVersion;

  static int target(RoomGameData data) => data['target'] as int? ?? 2;

  static bool available(RoomGameData? data) {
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
        if (game == RoomGame.carrom) 'physics': RoomCarromGame.seatSidesVersion,
        if (game == RoomGame.candy) 'battle': CandyBattle.roomVersion,
        'target': 2,
        'phase': 'lobby',
        'seats': {for (final key in slots) key: ''},
        'shots': <Map<String, int>>[],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> setTarget(String id, int count) => _change(id, (data, actor) {
    final occupied = players(data).length;
    if (data['phase'] != 'lobby' ||
        data['owner'] != actor ||
        count < 2 ||
        count > 4 ||
        (isCandyBattle(data) && count == 3) ||
        (game == RoomGame.eightBall && count != 2) ||
        occupied > count ||
        target(data) == count)
      return null;
    return {'target': count, ..._phase(data, occupied == count)};
  });

  Future<void> seat(String id, String slot) => _change(id, (data, actor) {
    if (data['phase'] != 'lobby' ||
        !slots.contains(slot) ||
        (game == RoomGame.eightBall && !slots.take(2).contains(slot)))
      return null;
    final seats = Map<String, dynamic>.from(data['seats'] as Map);
    if (seats[slot] != '') return null;
    for (final key in slots) {
      if (seats[key] == actor) seats[key] = '';
    }
    seats[slot] = actor;
    final occupied = seats.values.where((value) => value != '').length;
    return {'seats': seats, ..._phase(data, occupied == target(data))};
  });

  static RoomGameData _phase(RoomGameData data, bool playing) => {
    'phase': playing ? 'playing' : 'lobby',
    if (playing && isCandyBattle(data))
      'battleStartedAt': FieldValue.serverTimestamp(),
  };

  Future<void> leaveSeat(String id) => _change(id, (data, actor) {
    if (data['phase'] != 'lobby' || !players(data).contains(actor)) return null;
    return {
      'seats': {
        for (final key in slots)
          key: data['seats'][key] == actor ? '' : data['seats'][key],
      },
    };
  });

  Future<void> close(String id) =>
      _change(id, (_, actor) => {'phase': 'closed'});

  Future<void> shoot(String id, int index, CarromShot shot) =>
      play(id, index, shot.toMap(), pass: shot.skipped);

  Future<void> play(
    String id,
    int index,
    Map<String, int> action, {
    bool pass = false,
  }) => _change(id, (data, actor) {
    final shots = List<dynamic>.from(data['shots'] as List);
    final seated = players(data);
    if (data['phase'] != 'playing' ||
        shots.length != index ||
        index >= RoomCarromGame.maxShots ||
        !seated.contains(actor) ||
        (!pass && seated[index % seated.length] != actor))
      return null;
    return {
      'shots': [...shots, action],
    };
  });

  CollectionReference<RoomGameData> get viewers => table.collection('viewers');

  Future<void> markViewing(String id) async {
    final user = uid;
    if (user == null) return;
    await viewers.doc(user).set({
      'matchId': id,
      'seenAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _change(
    String id,
    RoomGameData? Function(RoomGameData data, String actor) change,
  ) async {
    final actor = uid;
    if (actor == null) throw StateError('سجّل الدخول أولاً.');
    await _db.runTransaction((tx) async {
      final data = (await tx.get(table)).data();
      if (data == null || data['id'] != id || !available(data)) return;
      final updates = change(data, actor);
      if (updates != null)
        tx.update(table, {
          ...updates,
          'updatedAt': FieldValue.serverTimestamp(),
        });
    });
  }
}
