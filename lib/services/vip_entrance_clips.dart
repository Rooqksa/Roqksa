import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

class VipEntranceClips {
  const VipEntranceClips();

  static const _partSize = 512 * 1024;
  static const maxBytes = 6 * 1024 * 1024;

  DocumentReference<Map<String, dynamic>> _clip(int level) =>
      FirebaseFirestore.instance.collection('vipEntranceClips').doc('$level');

  Stream<bool> watch(int level) =>
      _clip(level).snapshots().map((doc) => doc.data()?['parts'] is int);

  Future<Uint8List?> playback(int level) async {
    final document = _clip(level);
    final manifest = (await document.get()).data();
    final id = manifest?['id'];
    final count = manifest?['parts'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(id) ||
        count is! int ||
        count < 1 ||
        count > maxBytes ~/ _partSize) {
      return null;
    }
    final uploads = document.collection('uploads').doc(id).collection('parts');
    final snapshots = await Future.wait([
      for (var index = 0; index < count; index++) uploads.doc('$index').get(),
    ]);
    final video = BytesBuilder(copy: false);
    for (final snapshot in snapshots) {
      final blob = snapshot.data()?['bytes'];
      if (blob is! Blob || blob.bytes.isEmpty || blob.bytes.length > _partSize)
        return null;
      video.add(blob.bytes);
    }
    return video.takeBytes();
  }

  Future<void> save(int level, Uint8List bytes) async {
    if (bytes.length < 16 ||
        bytes.length > maxBytes ||
        String.fromCharCodes(bytes.sublist(4, 8)) != 'ftyp') {
      throw const FormatException('MP4');
    }
    final document = _clip(level);
    final upload = document.collection('uploads').doc();
    final count = (bytes.length + _partSize - 1) ~/ _partSize;
    final batch = FirebaseFirestore.instance.batch()
      ..set(document, {'id': upload.id, 'parts': count});
    for (var index = 0; index < count; index++) {
      final start = index * _partSize;
      batch.set(upload.collection('parts').doc('$index'), {
        'bytes': Blob(Uint8List.sublistView(
            bytes, start, math.min(start + _partSize, bytes.length))),
      });
    }
    await batch.commit();
  }

  Future<void> remove(int level) => _clip(level).delete();
}
