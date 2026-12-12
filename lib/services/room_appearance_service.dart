import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'subscription_tier.dart';

const officialRoomAppearance = 4;
const officialProfileAppearance = 6;
const subscribedProfileAppearances = [2, 3, 4];
const roomAppearanceTerm = Duration(days: 30);

class RoomAppearanceSubscription {
  const RoomAppearanceSubscription({
    this.expiresAt,
    this.tierId,
    this.design = officialRoomAppearance,
  });

  final DateTime? expiresAt;
  final String? tierId;
  final int design;

  bool get active => expiresAt?.isAfter(DateTime.now()) ?? false;
}

class RoomAppearanceService {
  const RoomAppearanceService();

  DocumentReference<Map<String, dynamic>> get _config =>
      FirebaseFirestore.instance.doc('appConfig/roomAppearances');

  DocumentReference<Map<String, dynamic>> get _tiers =>
      FirebaseFirestore.instance.doc('appConfig/subscriptionTiers');

  Stream<List<SubscriptionTier>> watchTiers() => _tiers.snapshots().map(
    (snapshot) => SubscriptionTier.fromConfig(snapshot.data()),
  );

  Future<void> saveTiers(List<SubscriptionTier> tiers) =>
      _tiers.set({for (final tier in tiers) tier.id: tier.toConfig()});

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
          tierId: data?['tierId'] as String?,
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

  DocumentReference<Map<String, dynamic>> _profileAppearance(String uid) =>
      FirebaseFirestore.instance.doc('profileAppearances/$uid');

  Stream<int> watchProfileAppearance(String uid) => Stream.multi((events) {
    Timer? expiry;
    final settings = _profileAppearance(uid).snapshots().listen(
      (snapshot) {
        expiry?.cancel();
        final data = snapshot.data();
        final design = data?['design'];
        final activatedAt = data?['activatedAt'];
        final expiresAt = activatedAt is Timestamp
            ? activatedAt.toDate().add(roomAppearanceTerm)
            : null;
        final remaining = expiresAt?.difference(DateTime.now());
        if (design is! int ||
            !subscribedProfileAppearances.contains(design) ||
            remaining == null ||
            remaining <= Duration.zero) {
          events.add(officialProfileAppearance);
          return;
        }
        events.add(design);
        expiry = Timer(remaining, () => events.add(officialProfileAppearance));
      },
      onError: events.addError,
      onDone: events.close,
    );
    events.onCancel = () async {
      expiry?.cancel();
      await settings.cancel();
    };
  });

  Future<void> chooseProfileAppearance(String uid, int design) async {
    final profile = _profileAppearance(uid);
    if (design == officialProfileAppearance) {
      await profile.delete();
      return;
    }
    await profile.firestore.runTransaction((transaction) async {
      final subscription = await transaction.get(_subscription(uid));
      final activatedAt = subscription.data()?['activatedAt'];
      if (activatedAt is! Timestamp) throw StateError('Inactive subscription');
      transaction.set(profile, {'design': design, 'activatedAt': activatedAt});
    });
  }

  Future<void> activate(String uid, {String? tierId}) async {
    final profile = _profileAppearance(uid);
    await profile.firestore.runTransaction((transaction) async {
      final current = await transaction.get(profile);
      final activation = {'activatedAt': FieldValue.serverTimestamp()};
      transaction.set(_subscription(uid), {
        ...activation,
        'tierId': tierId ?? FieldValue.delete(),
      }, SetOptions(merge: true));
      if (current.exists) transaction.update(profile, activation);
    });
  }
}
