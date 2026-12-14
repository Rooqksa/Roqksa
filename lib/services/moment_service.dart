import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'moment_media_native.dart'
    if (dart.library.js_interop) 'moment_media_web.dart';
import 'room_photo.dart';

enum MomentAudience {
  everyone('الجميع'),
  friends('الأصدقاء'),
  selected('محدّدون');

  const MomentAudience(this.label);
  final String label;
}

class Moment {
  Moment.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document)
    : id = document.id,
      owner = document.data()['owner'] as String,
      name = document.data()['name'] as String,
      mediaType = document.data()['mediaType'] as String,
      createdAt = (document.data()['createdAt'] as Timestamp?)?.toDate(),
      partCount = document.data()['partCount'] as int,
      hasPoster = document.data()['hasPoster'] == true;

  final String id;
  final String owner;
  final String name;
  final String mediaType;
  final DateTime? createdAt;
  final int partCount;
  final bool hasPoster;

  DateTime? get expiresAt => createdAt?.add(const Duration(hours: 24));
  bool get expired => expiresAt?.isAfter(DateTime.now()) == false;
  bool get isVideo => mediaType.startsWith('video/');
  bool get isText => mediaType == 'text/plain';
}

class MomentService {
  MomentService(this.uid);

  static const partSize = 512 * 1024;
  static const maxBytes = 6 * 1024 * 1024;
  static const mediaTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
  };

  final String uid;
  final FirebaseFirestore _database = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _moments =>
      _database.collection('moments');

  Stream<List<Moment>> watch({required bool public}) {
    final query = public
        ? _moments.where('public', isEqualTo: true)
        : _moments.where('viewerIds', arrayContains: uid);
    return query
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(Moment.fromDocument).toList());
  }

  Future<Map<String, String>> loadFriends() async {
    final documents = await _database
        .collection('friendships')
        .doc(uid)
        .collection('friends')
        .where('status', isEqualTo: 'accepted')
        .get();
    final names = await Future.wait(
      documents.docs.map((friend) async {
        final profile = await _database
            .collection('publicProfiles')
            .doc(friend.id)
            .get();
        final name = profile.data()?['displayName'];
        return MapEntry(
          friend.id,
          name is String && name.isNotEmpty ? name : 'عضو',
        );
      }),
    );
    return Map.fromEntries(names);
  }

  Future<void> publish({
    required MomentAudience audience,
    required Set<String> viewers,
    required String mediaType,
    required Uint8List bytes,
  }) async {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('الحد الأقصى لحجم الحالة ٦ ميغابايت.');
    }
    final poster = await _makePoster(bytes, mediaType);
    final profile = await _database.collection('publicProfiles').doc(uid).get();
    final displayName = profile.data()?['displayName'];
    final name = displayName is String && displayName.trim().isNotEmpty
        ? String.fromCharCodes(displayName.trim().runes.take(80))
        : 'عضو همس الخليج';
    final moment = _moments.doc();
    final partCount = (bytes.length + partSize - 1) ~/ partSize;
    final write = _database.batch();
    write.set(moment, {
      'owner': uid,
      'name': name,
      'public': audience == MomentAudience.everyone,
      'viewerIds': audience == MomentAudience.everyone
          ? [uid]
          : {uid, ...viewers}.toList(),
      'mediaType': mediaType,
      'partCount': partCount,
      'createdAt': FieldValue.serverTimestamp(),
      if (poster != null) 'hasPoster': true,
    });
    if (poster != null) {
      write.set(moment.collection('parts').doc('poster'), {
        'bytes': Blob(poster),
      });
    }
    for (var index = 0; index < partCount; index++) {
      final offset = index * partSize;
      write.set(moment.collection('parts').doc('$index'), {
        'bytes': Blob(
          Uint8List.sublistView(
            bytes,
            offset,
            math.min(offset + partSize, bytes.length),
          ),
        ),
      });
    }
    await write.commit();
  }

  Future<Uint8List?> _makePoster(Uint8List bytes, String type) async {
    try {
      if (type.startsWith('image/')) return await prepareRoomPhoto(bytes);
      if (type.startsWith('video/')) {
        final poster = await createMomentVideoPoster(bytes, type);
        if (poster != null && poster.lengthInBytes <= 192 * 1024) return poster;
      }
    } catch (_) {
      // Media remains publishable if the device cannot render a thumbnail.
    }
    return null;
  }

  Future<Uint8List?> loadPoster(Moment moment) async {
    if (moment.expired || moment.isText) return null;
    if (moment.hasPoster) {
      final snapshot = await _moments
          .doc(moment.id)
          .collection('parts')
          .doc('poster')
          .get(const GetOptions(source: Source.server));
      final bytes = snapshot.data()?['bytes'];
      return bytes is Blob ? bytes.bytes : null;
    }
    if (!moment.isVideo && moment.partCount == 1) {
      return prepareRoomPhoto(await load(moment));
    }
    return null;
  }

  Future<Uint8List> load(Moment moment) async {
    final parts = _moments.doc(moment.id).collection('parts');
    final documents = await Future.wait(
      List.generate(
        moment.partCount,
        (index) =>
            parts.doc('$index').get(const GetOptions(source: Source.server)),
      ),
    );
    final output = BytesBuilder(copy: false);
    for (final part in documents) {
      final bytes = part.data()?['bytes'];
      if (bytes is! Blob) throw const FormatException('الحالة غير متاحة.');
      output.add(bytes.bytes);
    }
    return output.takeBytes();
  }

  static Uint8List textBytes(String text) =>
      Uint8List.fromList(utf8.encode(text));
}
