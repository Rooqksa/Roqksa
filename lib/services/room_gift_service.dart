import 'package:cloud_firestore/cloud_firestore.dart';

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

typedef RoomGiftRank = ({String uid, int count});

class RoomGiftService {
  const RoomGiftService(this.room);

  final DocumentReference<Map<String, dynamic>> room;

  CollectionReference<Map<String, dynamic>> get _gifts =>
      room.collection('symbolicGifts');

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
        final uid =
            doc.data()[received ? 'recipientUid' : 'senderUid'] as String;
        counts.update(uid, (count) => count + 1, ifAbsent: () => 1);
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
