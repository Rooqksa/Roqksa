import 'package:cloud_firestore/cloud_firestore.dart';

enum VoiceWaveCollection {
  circular('موجات حول المايك'),
  pulse('موجات النبض'),
  rotating('الموجات الدوّارة'),
  fantasy('الموجات الخيالية');

  const VoiceWaveCollection(this.label);

  final String label;
  static const designsPerCollection = 50;

  Iterable<int> get ids => Iterable<int>.generate(
    designsPerCollection,
    (offset) => index * designsPerCollection + offset + 1,
  );
}

class VoiceWaveListing {
  const VoiceWaveListing({this.visible = true, this.price});

  final bool visible;
  final int? price;

  static String labelFor(int id) => 'موجة $id';
  String get priceLabel => switch (price) {
    null => 'غير مسعّرة',
    0 => 'مجانية',
    final amount => '$amount كونز',
  };
}

class VoiceWaveCatalog {
  const VoiceWaveCatalog();

  static const maxPrice = 1000000000;

  CollectionReference<Map<String, dynamic>> get _listings =>
      FirebaseFirestore.instance.collection('voiceWaveListings');

  Stream<Map<int, VoiceWaveListing>> watch() => _listings.snapshots().map(
    (snapshot) => {
      for (final doc in snapshot.docs)
        int.parse(doc.id): VoiceWaveListing(
          visible: doc.data()['visible'] != false,
          price: doc.data()['price'] as int?,
        ),
    },
  );

  Future<void> setVisible(int id, bool visible) => _listings.doc('$id').set(
    {'visible': visible},
    SetOptions(merge: true),
  );

  Future<void> setPrice(int id, int price) => _listings.doc('$id').set(
    {'price': price},
    SetOptions(merge: true),
  );
}
