import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'room_photo.dart';

class ProfilePhotoPolicy {
  const ProfilePhotoPolicy({this.paid = false, this.price = 1});

  final bool paid;
  final int price;
  static const maxPrice = 1000000000;
}

class ProfilePhotoService {
  const ProfilePhotoService();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _config =>
      _db.doc('appConfig/profilePhotos');

  DocumentReference<Map<String, dynamic>> _photo(String uid) =>
      _db.doc('profilePhotos/$uid');

  Stream<ProfilePhotoPolicy> watchPolicy() => _config.snapshots().map((doc) {
    final data = doc.data();
    final price = data?['price'];
    return ProfilePhotoPolicy(
      paid: data?['mode'] == 'subscription',
      price: price is int ? price : 1,
    );
  });

  Future<void> setPolicy(ProfilePhotoPolicy policy) => _config.set({
    'mode': policy.paid ? 'subscription' : 'free',
    'price': policy.price,
  });

  Stream<Map<String, dynamic>?> watchPhoto(String uid) =>
      _photo(uid).snapshots().map((doc) => doc.data());

  Stream<bool> watchSubscription(String uid) => Stream.multi((events) {
    Timer? timer;
    final sub = _db.doc('profilePhotoSubscriptions/$uid').snapshots().listen(
      (doc) {
        timer?.cancel();
        final expiry = doc.data()?['expiresAt'];
        final remaining = expiry is Timestamp
            ? expiry.toDate().difference(DateTime.now())
            : Duration.zero;
        final active = remaining > Duration.zero;
        events.add(active);
        if (active) timer = Timer(remaining, () => events.add(false));
      },
      onError: events.addError,
      onDone: events.close,
    );
    events.onCancel = () async {
      timer?.cancel();
      await sub.cancel();
    };
  });

  Future<bool> pickAndSave(String uid, {required bool animated}) async {
    final photo = await pickRoomPhoto(
      preserveAnimation: animated,
      requireAnimation: animated,
    );
    if (photo == null) return false;
    await _photo(uid).set({
      'still': Blob(animated ? await prepareRoomPhoto(photo) : photo),
      if (animated) 'animation': Blob(photo),
    });
    return true;
  }

  Future<void> remove(String uid) => _photo(uid).delete();

  Future<void> subscribe(String uid, int price) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    final token = await user?.getIdToken();
    if (token == null || user?.uid != uid || auth.currentUser?.uid != uid) {
      throw const FormatException('سجّل الدخول مجددًا للمتابعة.');
    }
    final response = await http.post(
      Uri.https('roqksa-agora.j222j2222.workers.dev', '/profile-photos/subscribe'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'price': price}),
    ).timeout(const Duration(seconds: 12));
    if (response.statusCode == 200) return;
    final body = jsonDecode(response.body);
    final error = body is Map ? body['error'] : null;
    throw FormatException(error is String ? error : 'تعذّر تفعيل الاشتراك.');
  }
}
