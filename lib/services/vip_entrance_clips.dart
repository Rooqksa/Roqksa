import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

enum VipEntranceFormat {
  mp4,
  svga;

  static VipEntranceFormat? fromManifest(Map<String, dynamic>? data) {
    if (data?['parts'] is! int) return null;
    return switch (data?['format']) {
      null || 'mp4' => mp4,
      'svga' => svga,
      _ => null,
    };
  }
}

class VipEntranceClips {
  const VipEntranceClips();

  static const _partSize = 512 * 1024;
  static const maxBytes = 6 * 1024 * 1024;

  DocumentReference<Map<String, dynamic>> _clip(int level) =>
      _slot('$level');

  DocumentReference<Map<String, dynamic>> _slot(String slot) =>
      FirebaseFirestore.instance.collection('vipEntranceClips').doc(slot);

  Stream<VipEntranceFormat?> watchSlot(String slot) => _slot(slot)
      .snapshots().map((doc) => VipEntranceFormat.fromManifest(doc.data()));

  Stream<VipEntranceFormat?> watch(int level) => _clip(level)
      .snapshots()
      .map((doc) => VipEntranceFormat.fromManifest(doc.data()));

  Future<VipEntranceFormat?> formatOf(int level) async =>
      VipEntranceFormat.fromManifest((await _clip(level).get()).data());

  Future<Uint8List?> playback(
    int level, {
    VipEntranceFormat format = VipEntranceFormat.mp4,
  }) => playbackSlot('$level', format: format);

  Future<Uint8List?> playbackSlot(String slot, {
    VipEntranceFormat format = VipEntranceFormat.svga,
  }) async {
    final document = _slot(slot);
    final manifest = (await document.get()).data();
    if (VipEntranceFormat.fromManifest(manifest) != format) return null;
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

  Future<void> save(
    int level,
    Uint8List bytes, {
    VipEntranceFormat format = VipEntranceFormat.mp4,
  }) async {
    final validHeader = switch (format) {
      VipEntranceFormat.mp4 => bytes.length >= 16 &&
          String.fromCharCodes(bytes.sublist(4, 8)) == 'ftyp',
      VipEntranceFormat.svga => hasSvgaHeader(bytes),
    };
    if (!validHeader || bytes.length > maxBytes) {
      throw FormatException(format.name);
    }
    final document = _clip(level);
    final upload = document.collection('uploads').doc();
    final count = (bytes.length + _partSize - 1) ~/ _partSize;
    final batch = FirebaseFirestore.instance.batch()
      ..set(document, {
        'id': upload.id,
        'parts': count,
        if (format == VipEntranceFormat.svga) 'format': format.name,
      });
    for (var index = 0; index < count; index++) {
      final start = index * _partSize;
      batch.set(upload.collection('parts').doc('$index'), {
        'bytes': Blob(Uint8List.sublistView(
            bytes, start, math.min(start + _partSize, bytes.length))),
      });
    }
    await batch.commit();
  }

  static bool hasSvgaHeader(Uint8List bytes) =>
      bytes.length >= 8 &&
      bytes.length <= maxBytes &&
      (bytes[0] & 15) == 8 &&
      (bytes[0] >> 4) <= 7 &&
      (bytes[1] & 32) == 0 &&
      ((bytes[0] << 8) | bytes[1]) % 31 == 0;

  // Every original in the sample pack is smaller than a single part.
  // Commit all eight manifests and parts together, so no partial import occurs.
  Future<void> importPack(Map<String, Uint8List> files) async {
    final expected = {'ring', 'gift50', 'gift51', 'gift52', 'charge', 'agent', 'great', 'car'};
    if (files.length != expected.length || !expected.containsAll(files.keys)) {
      throw const FormatException('pack');
    }
    final db = FirebaseFirestore.instance;
    final batch = db.batch();
    for (final entry in files.entries) {
      final bytes = entry.value;
      if (!hasSvgaHeader(bytes) || bytes.length > _partSize) {
        throw const FormatException('pack');
      }
      final doc = _slot(entry.key);
      final upload = doc.collection('uploads').doc();
      batch.set(doc, {'id': upload.id, 'parts': 1, 'format': 'svga'});
      batch.set(upload.collection('parts').doc('0'), {'bytes': Blob(bytes)});
    }
    await batch.commit();
  }

  Future<void> assignCar(int level) async {
    RangeError.checkValueInInterval(level, 1, 19);
    final bytes = await playbackSlot('car');
    if (bytes == null) throw const FormatException('car');
    await save(level, bytes, format: VipEntranceFormat.svga);
  }

  Future<void> remove(int level) => _clip(level).delete();
}
