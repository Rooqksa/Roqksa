import 'package:cloud_firestore/cloud_firestore.dart';

class TribeArmySetup {
  TribeArmySetup({required this.castle, required Set<int> soldiers})
    : soldiers = Set.unmodifiable(soldiers);

  factory TribeArmySetup.fromData(Map<String, dynamic> data) => TribeArmySetup(
    castle: data['castle'] as int,
    soldiers: (data['soldiers'] as List).cast<int>().toSet(),
  );

  final int castle;
  final Set<int> soldiers;
}

class TribeArmyService {
  const TribeArmyService();

  DocumentReference<Map<String, dynamic>> _setup(String tribeId) =>
      FirebaseFirestore.instance.doc('tribes/$tribeId/game/setup');

  Stream<TribeArmySetup?> watch(String tribeId) =>
      _setup(tribeId).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : TribeArmySetup.fromData(data);
      });

  Future<void> save(String tribeId, TribeArmySetup setup) async {
    final ref = _setup(tribeId);
    final marker = ref.firestore.doc('worldCastles/$tribeId');
    await ref.firestore.runTransaction<void>((transaction) async {
      final entry = await transaction.get(marker);
      transaction.set(ref, {
        'castle': setup.castle,
        'soldiers': setup.soldiers.toList()..sort(),
      });
      if (entry.exists && entry.data()!['castle'] != setup.castle) {
        transaction.update(marker, {'castle': setup.castle});
      }
    });
  }
}
