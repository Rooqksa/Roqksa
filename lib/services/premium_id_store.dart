import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

typedef PremiumIdListing = ({String displayId, int price, String style, int priceSar, int rewardCoins, int rewardVip, String badge, String badgeImage});
typedef PremiumIdAlias = ({String displayId, String style});

class PremiumIdStore {
  const PremiumIdStore();

  static const maxPrice = 1000000000;

  Stream<List<PremiumIdListing>> watchListings() => FirebaseFirestore.instance
      .collection('premiumIdListings')
      .orderBy('displayId')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            if (doc.data() case {
              'displayId': final String id,
              'price': final int price,
            })
              (
                displayId: id,
                price: price,
                style: doc.data()['style'] as String? ?? 'ember',
                priceSar: doc.data()['priceSar'] as int? ?? 0,
                rewardCoins: doc.data()['rewardCoins'] as int? ?? 0,
                rewardVip: doc.data()['rewardVip'] as int? ?? 0,
                badge: doc.data()['badge'] as String? ?? '',
                badgeImage: doc.data()['badgeImage'] as String? ?? '',
              ),
        ],
      );

  Stream<PremiumIdAlias?> watchAlias(String uid) => FirebaseFirestore.instance
      .collection('memberAliases')
      .doc(uid)
      .snapshots()
      .map((snapshot) {
        final data = snapshot.data();
        final id = data?['displayId'];
        return id is String && id.isNotEmpty
            ? (displayId: id, style: data?['style'] as String? ?? 'ember')
            : null;
      });

  Future<void> list(PremiumIdListing listing) => _change('list', {
    'premiumId': listing.displayId.trim(),
    'price': listing.price,
    'style': listing.style,
    'priceSar': listing.priceSar,
    'rewardCoins': listing.rewardCoins,
    'rewardVip': listing.rewardVip,
    'badge': listing.badge,
    'badgeImage': listing.badgeImage,
  });

  Future<void> setAliasStyle(String uid, PremiumIdAlias active, String style) =>
      _change('set-style', {
        'targetUid': uid,
        'premiumId': active.displayId,
        'style': style,
      });

  Future<void> unlist(String id) => _change('unlist', {'premiumId': id});

  Future<void> purchase(PremiumIdListing listing) => _change('purchase', {
    'premiumId': listing.displayId,
    'price': listing.price,
    'priceSar': listing.priceSar,
    'rewardCoins': listing.rewardCoins,
    'rewardVip': listing.rewardVip,
    'badge': listing.badge,
    'badgeImage': listing.badgeImage,
  });

  Future<void> _change(String action, Map<String, Object> fields) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null || FirebaseAuth.instance.currentUser?.uid != user?.uid) {
      throw StateError('سجّل الدخول أولاً.');
    }
    final response = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/premium-ids/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(fields),
        )
        .timeout(const Duration(seconds: 20));
    if (FirebaseAuth.instance.currentUser?.uid != user?.uid) {
      throw StateError('تغيّر الحساب.');
    }
    final body = jsonDecode(response.body);
    if (response.statusCode != 200 || body is! Map || body['ok'] != true) {
      throw StateError(
        body is Map && body['error'] is String
            ? body['error'] as String
            : 'تعذّر إكمال العملية. حاول مرة أخرى.',
      );
    }
  }
}
