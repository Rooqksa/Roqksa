import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

typedef ChatDocument = DocumentSnapshot<Map<String, dynamic>>;

class DirectChatService {
  final _db = FirebaseFirestore.instance;
  static const videoPartSize = 512 * 1024;
  static const maxVideoBytes = 6 * 1024 * 1024;
  static const videoTypes = {'mp4': 'video/mp4', 'mov': 'video/quicktime'};

  Future<Uint8List> loadVideo(ChatDocument message) async {
    final count = (message.data()?['video'] as Map?)?['parts'];
    if (count is! int || count < 1 || count > maxVideoBytes ~/ videoPartSize) {
      throw const FormatException('المقطع غير متاح.');
    }
    final parts = message.reference.collection('videoParts');
    final snapshots = await Future.wait([
      for (var index = 0; index < count; index++)
        parts.doc('$index').get(const GetOptions(source: Source.server)),
    ]);
    final bytes = BytesBuilder(copy: false);
    for (final snapshot in snapshots) {
      final part = snapshot.data()?['bytes'];
      if (part is! Blob) throw const FormatException('المقطع غير متاح.');
      bytes.add(part.bytes);
    }
    return bytes.takeBytes();
  }

  Future<void> sendVideo(
    DocumentReference<Map<String, dynamic>> chat,
    String sender,
    String type,
    Uint8List bytes, {
    String? mentionUid,
    String? replyId,
  }) {
    if (!videoTypes.containsValue(type) ||
        bytes.isEmpty ||
        bytes.length > maxVideoBytes) {
      throw const FormatException(
        'اختر فيديو MP4 أو MOV بحجم ٦ ميغابايت أو أقل.',
      );
    }
    return _send(
      chat,
      sender,
      'مقطع فيديو',
      mentionUid: mentionUid,
      replyId: replyId,
      videoType: type,
      video: bytes,
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> conversations(String uid) => _db
      .collection('directConversations')
      .where('memberIds', arrayContains: uid)
      .snapshots();

  Future<DocumentReference<Map<String, dynamic>>> open(
    String uid,
    String peer,
  ) {
    final members = [uid, peer]..sort();
    final chat = _db.collection('directConversations').doc(members.join('~'));
    return _db.runTransaction((transaction) async {
      if (!(await transaction.get(chat)).exists) {
        transaction.set(chat, {'memberIds': members});
      }
      return chat;
    });
  }

  static int unreadFor(Map<String, dynamic> data, String uid) {
    final counts = data['messageCounts'] as Map?;
    final reads = data['readCounts'] as Map?;
    final received = (counts?.entries.where((entry) => entry.key != uid) ?? [])
        .fold<int>(0, (sum, entry) => sum + (entry.value as int));
    final unread = received - (reads?[uid] as int? ?? 0);
    return unread > 0 ? unread : 0;
  }

  Future<void> markRead(
    DocumentReference<Map<String, dynamic>> chat,
    String uid,
    int sequence,
  ) async {
    await _db.runTransaction((transaction) async {
      final data = (await transaction.get(chat)).data();
      if (data == null) return;
      final reads = data['readCounts'] as Map?;
      if (sequence <= (reads?[uid] as int? ?? 0)) return;
      transaction.update(chat, {'readCounts.$uid': sequence});
    });
  }

  Future<void> send(
    DocumentReference<Map<String, dynamic>> chat,
    String sender,
    String text, {
    String? mentionUid,
    String? replyId,
  }) => _send(chat, sender, text, mentionUid: mentionUid, replyId: replyId);

  Future<void> _send(
    DocumentReference<Map<String, dynamic>> chat,
    String sender,
    String text, {
    String? mentionUid,
    String? replyId,
    String? videoType,
    Uint8List? video,
  }) async {
    final message = chat.collection('messages').doc();
    final parts = video == null
        ? 0
        : (video.length + videoPartSize - 1) ~/ videoPartSize;
    await _db.runTransaction((transaction) async {
      final data = (await transaction.get(chat)).data();
      final counts = data?['messageCounts'] as Map?;
      final sequence = (counts?[sender] as int? ?? 0) + 1;
      transaction.set(message, {
        'senderId': sender,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
        'sequence': sequence,
        if (mentionUid != null) 'mentionUid': mentionUid,
        if (replyId != null) 'replyId': replyId,
        if (video != null) 'video': {'type': videoType, 'parts': parts},
      });
      if (video != null) {
        for (var index = 0; index < parts; index++) {
          final start = index * videoPartSize;
          transaction.set(message.collection('videoParts').doc('$index'), {
            'bytes': Blob(
              Uint8List.sublistView(
                video,
                start,
                math.min(start + videoPartSize, video.length),
              ),
            ),
          });
        }
      }
      transaction.update(chat, {
        'lastMessage': text,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastMessageId': message.id,
        'messageCounts.$sender': sequence,
      });
    });
  }
}
