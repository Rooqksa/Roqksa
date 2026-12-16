import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

const roomGiftSymbols = ['🌹', '🚗', '❤️', '🎁', '💎', '👑', '🦋', '⭐', '🎉'];

String roomGiftName(String symbol) => switch (symbol) {
  '🌹' => 'وردة',
  '🚗' => 'سيارة',
  '❤️' => 'قلب',
  '🎁' => 'هدية',
  '💎' => 'ألماسة',
  '👑' => 'تاج',
  '🦋' => 'فراشة',
  '⭐' => 'نجمة',
  '🎉' => 'احتفال',
  _ => 'هدية',
};

CollectionReference<Map<String, dynamic>> _profileGifts(
  FirebaseFirestore firestore,
  String uid,
) => firestore.collection('receivedProfileGifts').doc(uid).collection('gifts');

Query<Map<String, dynamic>> receivedProfileGifts(String uid) => _profileGifts(
  FirebaseFirestore.instance,
  uid,
).orderBy('createdAt', descending: true);

class RoomGiftCatalog {
  const RoomGiftCatalog();

  Stream<Map<int, int>> prices() => FirebaseFirestore.instance
      .collection('roomGiftListings')
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            if (int.tryParse(doc.id) case final int id)
              if (doc.data()['price'] case final int price) id: price,
        },
      );

  Future<void> setPrice(int id, int price) =>
      _request('configure', {'id': id, 'price': price});

  Future<void> _request(String action, Map<String, Object> body) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null) throw StateError('سجّل الدخول أولًا.');
    Future<http.Response> post() => http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/room-gifts/$action',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 14));

    final http.Response response;
    try {
      response = await post();
    } on TimeoutException {
      if (action != 'send' ||
          FirebaseAuth.instance.currentUser?.uid != user?.uid) {
        rethrow;
      }
      final retry = await post();
      _requireSuccess(retry);
      return;
    }
    _requireSuccess(response);
  }

  void _requireSuccess(http.Response response) {
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw StateError(
        data is Map && data['error'] is String
            ? data['error'] as String
            : 'تعذر إتمام عملية الهدية.',
      );
    }
  }
}

enum RoomGiftPeriod {
  day('يومي'),
  week('أسبوعي'),
  month('شهري'),
  all('قاعة الشرف');

  const RoomGiftPeriod(this.label);
  final String label;

  ({DateTime start, DateTime end})? window(
    DateTime now, {
    bool previousWeek = false,
  }) {
    if (this == all) return null;
    const riyadhOffset = Duration(hours: 3);
    final local = now.toUtc().add(riyadhOffset);
    final today = DateTime.utc(local.year, local.month, local.day);
    final monday = today.subtract(
      Duration(days: today.weekday - DateTime.monday),
    );
    final weekStart = previousWeek
        ? monday.subtract(const Duration(days: 7))
        : monday;
    final (start, end) = switch (this) {
      day => (today, today.add(const Duration(days: 1))),
      week => (weekStart, weekStart.add(const Duration(days: 7))),
      month => (
        DateTime.utc(local.year, local.month),
        DateTime.utc(local.year, local.month + 1),
      ),
      all => throw StateError('All-time rankings have no date window.'),
    };
    return (
      start: start.subtract(riyadhOffset),
      end: end.subtract(riyadhOffset),
    );
  }
}

typedef RoomGiftEvent = ({String id, Map<String, dynamic> data});

typedef RoomGiftRank = ({String uid, int count});

class RoomGiftService {
  const RoomGiftService(this.room);

  final DocumentReference<Map<String, dynamic>> room;

  CollectionReference<Map<String, dynamic>> get _gifts =>
      room.collection('symbolicGifts');

  Stream<List<RoomGiftEvent>> live(DateTime joinedAt) {
    final query = _gifts
        .where(
          'createdAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(joinedAt),
        )
        .orderBy('createdAt', descending: true)
        .limit(25);
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subscription;
    late final StreamController<List<RoomGiftEvent>> events;
    events = StreamController.broadcast(
      onListen: () {
        subscription = query.snapshots().listen((snapshot) {
          final added = <RoomGiftEvent>[
            for (final change in snapshot.docChanges)
              if (change.type == DocumentChangeType.added)
                if (change.doc.data() case final Map<String, dynamic> data)
                  (id: change.doc.id, data: data),
          ];
          if (added.isNotEmpty) events.add(added);
        }, onError: events.addError);
      },
      onCancel: () {
        unawaited(subscription?.cancel());
        subscription = null;
      },
    );
    return events.stream;
  }

  Future<void> sendDesign(int id, int price, List<String> recipients) =>
      const RoomGiftCatalog()._request('send', {
        'roomId': room.id,
        if (recipients.length == 1)
          'recipient': recipients.single
        else
          'recipients': recipients,
        'id': id,
        'price': price,
        'requestId': _gifts.doc().id,
      });

  Future<void> send({
    required String senderUid,
    required String senderName,
    required String recipientUid,
    required String gift,
  }) async {
    final database = room.firestore;
    final event = _gifts.doc();
    final receipt = {'gift': gift, 'createdAt': FieldValue.serverTimestamp()};
    final batch = database.batch();
    batch.set(event, {
      ...receipt,
      'senderUid': senderUid,
      'recipientUid': recipientUid,
    });
    batch.set(database.collection('profileGiftOrigins').doc(event.id), {
      'roomId': room.id,
    });
    batch.set(_profileGifts(database, recipientUid).doc(event.id), receipt);
    batch.set(room.collection('messages').doc(), {
      'senderId': senderUid,
      'senderName': senderName,
      'text': gift,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<List<RoomGiftRank>> rank(
    RoomGiftPeriod period, {
    required bool received,
    required bool previousWeek,
  }) async {
    final now = DateTime.now();
    final window = period.window(now, previousWeek: previousWeek);
    final cutoff = window == null || window.end.isAfter(now) ? now : window.end;
    Query<Map<String, dynamic>> query = _gifts
        .where('createdAt', isLessThan: Timestamp.fromDate(cutoff))
        .orderBy('createdAt', descending: true);
    if (window != null) {
      query = query.where(
        'createdAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(window.start),
      );
    }
    const pageSize = 200;
    final counts = <String, int>{};
    var page = await query.limit(pageSize).get();
    while (true) {
      for (final doc in page.docs) {
        final data = doc.data();
        final recipients = data['recipientUids'] is List
            ? (data['recipientUids'] as List).whereType<String>().toList()
            : [if (data['recipientUid'] case final String uid) uid];
        if (received) {
          for (final uid in recipients) {
            counts.update(uid, (count) => count + 1, ifAbsent: () => 1);
          }
        } else if (data['senderUid'] case final String uid) {
          counts.update(
            uid,
            (count) => count + recipients.length,
            ifAbsent: () => recipients.length,
          );
        }
      }
      if (page.docs.length < pageSize) break;
      page = await query
          .startAfterDocument(page.docs.last)
          .limit(pageSize)
          .get();
    }
    return counts.entries
        .map((item) => (uid: item.key, count: item.value))
        .toList()
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount == 0 ? a.uid.compareTo(b.uid) : byCount;
      });
  }
}
