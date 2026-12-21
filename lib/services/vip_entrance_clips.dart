import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class VipEntranceClips {
  const VipEntranceClips();

  static const maxBytes = 24 * 1024 * 1024;

  DocumentReference<Map<String, dynamic>> _clip(int level) =>
      FirebaseFirestore.instance.collection('vipEntranceClips').doc('$level');

  Stream<bool> watch(int level) =>
      _clip(level).snapshots().map((doc) => doc.exists);

  Future<Uri?> playback(int level) async {
    final id = (await _clip(level).get()).data()?['id'];
    if (id is! String || !RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(id))
      return null;
    final url = await FirebaseStorage.instance
        .ref('vip-entrance/$level/$id.mp4')
        .getDownloadURL();
    return Uri.parse(url);
  }

  Future<void> save(int level, Uint8List bytes) async {
    if (bytes.length < 16 ||
        bytes.length >= maxBytes ||
        String.fromCharCodes(bytes.sublist(4, 8)) != 'ftyp') {
      throw const FormatException('MP4');
    }
    final document = _clip(level);
    final id = document.parent.doc().id;
    final object = FirebaseStorage.instance.ref('vip-entrance/$level/$id.mp4');
    await object.putData(bytes, SettableMetadata(contentType: 'video/mp4'));
    await document.set({'id': id});
  }

  Future<void> remove(int level) => _clip(level).delete();
}
