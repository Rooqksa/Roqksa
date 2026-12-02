import 'package:cloud_firestore/cloud_firestore.dart';

typedef ChatDocument = DocumentSnapshot<Map<String, dynamic>>;

class DirectChatService {
  final _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> conversations(String uid) => _db
      .collection('directConversations')
      .where('memberIds', arrayContains: uid)
      .snapshots();

  Future<DocumentReference<Map<String, dynamic>>> open(String uid, String peer) {
    final members = [uid, peer]..sort();
    final chat = _db.collection('directConversations').doc(members.join('~'));
    return _db.runTransaction((transaction) async {
      if (!(await transaction.get(chat)).exists) {
        transaction.set(chat, {'memberIds': members});
      }
      return chat;
    });
  }

  Future<void> send(
    DocumentReference<Map<String, dynamic>> chat,
    String sender,
    String text, {
    String? mentionUid,
    String? replyId,
  }) async {
    final batch = _db.batch();
    batch.set(chat.collection('messages').doc(), {
      'senderId': sender,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      if (mentionUid != null) 'mentionUid': mentionUid,
      if (replyId != null) 'replyId': replyId,
    });
    batch.update(chat, {
      'lastMessage': text,
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}
