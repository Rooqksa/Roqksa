import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

const officialRoomAppearance = 4;
const roomAppearanceTerm = Duration(days: 30);

class RoomAppearanceSubscription {
  const RoomAppearanceSubscription({
    this.expiresAt,
    this.design = officialRoomAppearance,
  });

  final DateTime? expiresAt;
  final int design;

  bool get active => expiresAt?.isAfter(DateTime.now()) ?? false;
}

class RoomAppearanceService {
  const RoomAppearanceService();

  DocumentReference<Map<String, dynamic>> get _config =>
      FirebaseFirestore.instance.doc('appConfig/roomAppearances');

  DocumentReference<Map<String, dynamic>> _subscription(String uid) =>
      FirebaseFirestore.instance.doc('roomAppearanceSubscriptions/$uid');

  Stream<bool> visibility() => _config.snapshots().map(
    (snapshot) => snapshot.data()?['visible'] as bool? ?? true,
  );

  Future<void> setVisible(bool visible) => _config.set({'visible': visible});

  Stream<RoomAppearanceSubscription> watch(String uid) => Stream.multi((
    events,
  ) {
    Timer? expiry;
    final subscription = _subscription(uid).snapshots().listen(
      (snapshot) {
        expiry?.cancel();
        final data = snapshot.data();
        final activatedAt = data?['activatedAt'];
        final design = data?['design'];
        final state = RoomAppearanceSubscription(
          expiresAt: activatedAt is Timestamp
              ? activatedAt.toDate().add(roomAppearanceTerm)
              : null,
          design: design is int && design >= 1 && design <= 7
              ? design
              : officialRoomAppearance,
        );
        events.add(state);
        if (state.active) {
          expiry = Timer(state.expiresAt!.difference(DateTime.now()), () {
            events.add(RoomAppearanceSubscription(expiresAt: state.expiresAt));
          });
        }
      },
      onError: events.addError,
      onDone: events.close,
    );
    events.onCancel = () async {
      expiry?.cancel();
      await subscription.cancel();
    };
  });

  Future<void> choose(String uid, int design) =>
      _subscription(uid).update({'design': design});

  Future<void> activate(String uid) => _subscription(
    uid,
  ).set({'activatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
}
