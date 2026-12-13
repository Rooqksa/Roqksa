import 'package:cloud_firestore/cloud_firestore.dart';

class GiftedMicWaveService {
  const GiftedMicWaveService();

  static const maxTextLength = 24;

  DocumentReference<Map<String, dynamic>> _wave(String uid) =>
      FirebaseFirestore.instance.collection('giftedMicWaves').doc(uid);

  Stream<String?> watch(String uid) =>
      _wave(uid)
          .snapshots()
          .map((snapshot) => snapshot.data()?['text'] as String?);

  Future<void> grant(String uid, String text) async {
    final label = text.trim();
    if (label.isEmpty ||
        label.length > maxTextLength ||
        RegExp(r'[\r\n\u2028\u2029]').hasMatch(label)) {
      throw StateError('اكتب نصًا من سطر واحد بحد أقصى $maxTextLength حرفًا.');
    }
    await _wave(uid)
        .set({'text': label, 'updatedAt': FieldValue.serverTimestamp()});
  }

  Future<void> revoke(String uid) => _wave(uid).delete();
}
