import 'package:cloud_firestore/cloud_firestore.dart';

class VipAvatarFramesService {
  const VipAvatarFramesService();

  static const count = 19;
  static const frameCount = 20;
  static const _legacyCount = 17;

  static final defaults = List<int>.unmodifiable(
    List.generate(count, (index) => index + 1),
  );

  DocumentReference<Map<String, dynamic>> get _document =>
      FirebaseFirestore.instance.collection('appConfig').doc('vipAvatarFrames');

  static List<int> _framesOf(Map<String, dynamic>? data) {
    final frames = data?['frames'];
    if (frames is List &&
        (frames.length == count || frames.length == _legacyCount) &&
        frames.every((frame) => frame is int && frame >= 1 && frame <= frameCount)) {
      return List<int>.unmodifiable([
        ...frames.cast<int>(),
        ...defaults.skip(frames.length),
      ]);
    }
    return defaults;
  }

  Stream<List<int>> watch() =>
      _document.snapshots().map((snapshot) => _framesOf(snapshot.data()));

  Future<void> assign({required int level, required int frame}) async {
    RangeError.checkValueInInterval(level, 1, count, 'level');
    RangeError.checkValueInInterval(frame, 1, frameCount, 'frame');
    final document = _document;
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      final frames = [..._framesOf(snapshot.data())];
      frames[level - 1] = frame;
      transaction.set(document, {'frames': frames});
    });
  }
}
