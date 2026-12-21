import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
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
    this.price = 0,
  });

  factory ChatFrameListing.fromData(Map<String, dynamic> data) =>
      ChatFrameListing(
        visible: data['visible'] == true,
        placement: ChatFramePlacement.values.firstWhere(
          (value) => value.name == data['placement'],
          orElse: () => ChatFramePlacement.private,
        ),
        level: data['level'] as int? ?? 1,
        price: data['price'] as int? ?? 0,
      );

  final bool visible;
  final ChatFramePlacement placement;
  final int level;
  final int price;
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
      'price': listing.price,
    });
    if (recipient != null) batch.set(_gift(recipient, id), {'id': id});
    return batch.commit();
  }

  Stream<Set<int>> watchPurchases(String uid) => _db
      .collection('chatFramePurchases/$uid/frames')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => int.tryParse(doc.id))
            .whereType<int>()
            .toSet(),
      );

  Future<void> purchase(String uid, int id, int price) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (user?.uid != uid || token == null) {
      throw const FormatException('سجّل الدخول للمتابعة.');
    }
    final response = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/chat-frames/purchase',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'id': id, 'price': price}),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 200) return;
    final data = jsonDecode(response.body);
    final message = data is Map ? data['error'] : null;
    throw FormatException(message is String ? message : 'تعذّر شراء الإطار.');
  }

  Future<void> equip(String uid, int id, String source) =>
      _db.doc('chatFrameEquipped/$uid').set({'id': id, 'source': source});

  Future<void> unequip(String uid) =>
      _db.doc('chatFrameEquipped/$uid').delete();
}
