import 'package:cloud_firestore/cloud_firestore.dart';

class AccountOptionsService {
  const AccountOptionsService();

  DocumentReference<Map<String, dynamic>> get _settings =>
      FirebaseFirestore.instance.doc('appConfig/accountOptions');

  Stream<bool> visibility() => _settings.snapshots().map(
    (snapshot) => snapshot.data()?['visible'] != false,
  );

  Future<void> setVisible(bool visible) => _settings.set({'visible': visible});
}
