import 'package:cloud_firestore/cloud_firestore.dart';

class MicStyleService {
  const MicStyleService();

  DocumentReference<Map<String, dynamic>> get _config =>
      FirebaseFirestore.instance.doc('appConfig/micSubscription');

  Stream<bool> visibility() => _config.snapshots().map(
    (snapshot) => snapshot.data()?['visible'] as bool? ?? true,
  );

  Future<void> setVisible(bool visible) => _config.set({'visible': visible});

  DocumentReference<Map<String, dynamic>> _style(String uid) =>
      FirebaseFirestore.instance.doc('micStyles/$uid');

  Stream<({int design, int? rgb})?> watch(String uid) =>
      _style(uid).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null
            ? null
            : (design: data['design'] as int, rgb: data['rgb'] as int?);
      });

  Future<void> save(String uid, int design, {int? rgb}) =>
      _style(uid).set({'design': design, if (rgb != null) 'rgb': rgb});
}
