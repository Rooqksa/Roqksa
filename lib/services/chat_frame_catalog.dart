import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatFramePlacement {
  private('إهداء فقط'),
  store('المتجر'),
  vip('VIP');

  const ChatFramePlacement(this.label);
  final String label;
}

class ChatFrameListing {
  const ChatFrameListing({
    this.visible = false,
    this.placement = ChatFramePlacement.private,
    this.level = 1,
  });

  factory ChatFrameListing.fromData(Map<String, dynamic> data) =>
      ChatFrameListing(
        visible: data['visible'] == true,
        placement: ChatFramePlacement.values.firstWhere(
          (value) => value.name == data['placement'],
          orElse: () => ChatFramePlacement.private,
        ),
        level: data['level'] as int? ?? 1,
      );

  final bool visible;
  final ChatFramePlacement placement;
  final int level;
}

class ChatFrameCatalog {
  const ChatFrameCatalog();

  static const count = 30;

  static String artwork(int id) => 'assets/chat-frames/$id.webp';

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Stream<Map<int, ChatFrameListing>> watchListings() => _db
      .collection('chatFrameListings')
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            if (int.tryParse(doc.id) case final id?)
              id: ChatFrameListing.fromData(doc.data()),
        },
      );

  DocumentReference<Map<String, dynamic>> _gift(String uid, int id) =>
      _db.doc('chatFrameGifts/$uid/frames/$id');

  Stream<Set<int>> watchGifts(String uid) => _db
      .collection('chatFrameGifts/$uid/frames')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => int.tryParse(doc.id))
            .whereType<int>()
            .toSet(),
      );

  Stream<({int id, String source})?> watchEquipped(String uid) =>
      _db.doc('chatFrameEquipped/$uid').snapshots().map((snapshot) {
        final data = snapshot.data();
        final id = data?['id'];
        final source = data?['source'];
        return id is int && id >= 1 && id <= count && source is String
            ? (id: id, source: source)
            : null;
      });

  Future<void> configure(
    int id,
    ChatFrameListing listing, {
    String? recipient,
  }) {
    final batch = _db.batch();
    batch.set(_db.doc('chatFrameListings/$id'), {
      'visible': listing.visible,
      'placement': listing.placement.name,
      'level': listing.level,
    });
    if (recipient != null) batch.set(_gift(recipient, id), {'id': id});
    return batch.commit();
  }

  Future<void> equip(String uid, int id, String source) =>
      _db.doc('chatFrameEquipped/$uid').set({'id': id, 'source': source});

  Future<void> unequip(String uid) =>
      _db.doc('chatFrameEquipped/$uid').delete();
}
