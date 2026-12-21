import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

class PrivateCpFrameService {
  const PrivateCpFrameService();

  static const maxBytes = 850 * 1024;
  static const maxDurationDays = 3650;
  static const artworkId = 'cp33';

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get _artwork =>
      _db.collection('cpFrameArtwork').doc(artworkId);

  DocumentReference<Map<String, dynamic>> _gift(String uid) =>
      _db.collection('cpFrameGifts').doc(uid);

  Stream<bool> watchGift(String uid) {
    late final StreamController<bool> output;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subscription;
    Timer? expiry;
    output = StreamController<bool>(
      onListen: () {
        subscription = _gift(uid).snapshots().listen((snapshot) {
          expiry?.cancel();
          final gift = snapshot.data();
          if (gift?['artworkId'] != artworkId) {
            output.add(false);
            return;
          }
          final days = gift?['durationDays'];
          if (days == null) {
            output.add(true);
            return;
          }
          final grantedAt = gift?['grantedAt'];
          if (days is! int ||
              days < 1 ||
              days > maxDurationDays ||
              grantedAt is! Timestamp) {
            output.add(false);
            return;
          }
          final deadline = grantedAt.toDate().add(Duration(days: days));
          // Web timers have a maximum delay, so wake daily for long gifts.
          void check() {
            final remaining = deadline.difference(DateTime.now());
            output.add(remaining > Duration.zero);
            if (remaining > Duration.zero) {
              const day = Duration(days: 1);
              expiry = Timer(remaining < day ? remaining : day, check);
            }
          }

          check();
        }, onError: (Object error, StackTrace trace) {
          expiry?.cancel();
          output.addError(error, trace);
        });
      },
      onCancel: () {
        expiry?.cancel();
        return subscription?.cancel();
      },
    );
    return output.stream;
  }

  Stream<Uint8List?> watchArtwork() => _artwork.snapshots().map((snapshot) {
        final bytes = snapshot.data()?['bytes'];
        return bytes is Blob ? bytes.bytes : null;
      });

  Future<void> upload(Uint8List bytes) {
    if (bytes.length < 16 ||
        bytes.length > maxBytes ||
        String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(bytes.sublist(8, 12)) != 'WEBP') {
      throw const FormatException('WebP');
    }
    return _artwork.set({
      'bytes': Blob(bytes),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> grant(String uid, {required int? durationDays}) {
    if (durationDays != null) {
      RangeError.checkValueInInterval(durationDays, 1, maxDurationDays);
    }
    return _gift(uid).set({
      'artworkId': artworkId,
      'grantedAt': FieldValue.serverTimestamp(),
      'durationDays': durationDays,
    });
  }
}
