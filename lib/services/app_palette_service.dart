import 'package:cloud_firestore/cloud_firestore.dart';

import '../widgets/roqksa_palette.dart';

class AppPaletteService {
  const AppPaletteService();

  DocumentReference<Map<String, dynamic>> get _settings =>
      FirebaseFirestore.instance.doc('appConfig/appPalette');

  Stream<RoqksaPalette> watch() => _settings.snapshots().map(
    (snapshot) => RoqksaPalette.fromId(snapshot.data()?['palette']),
  );

  Future<void> setPalette(RoqksaPalette palette) =>
      _settings.set({'palette': palette.name});
}
