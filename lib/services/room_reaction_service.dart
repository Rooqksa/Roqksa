import 'package:cloud_firestore/cloud_firestore.dart';

class RoomReactionService {
  const RoomReactionService();

  static const defaultFreePacks = {1};
  static const packCount = 4;
  static const stickersPerPack = 12;

  DocumentReference<Map<String, dynamic>> get _settings =>
      FirebaseFirestore.instance.doc('appConfig/roomReactions');

  Set<int> _decodeFreePacks(Map<String, dynamic>? data) {
    final value = data?['freePacks'];
    return value is List ? value.whereType<int>().toSet() : {...defaultFreePacks};
  }

  Stream<Set<int>> watchFreePacks() =>
      _settings.snapshots().map((snapshot) => _decodeFreePacks(snapshot.data()));

  Future<void> setPackFree(int pack, bool enabled) async {
    final settings = _settings;
    await settings.firestore.runTransaction((transaction) async {
      final packs = _decodeFreePacks((await transaction.get(settings)).data());
      if (enabled) {
        packs.add(pack);
      } else {
        packs.remove(pack);
      }
      transaction.set(settings, {'freePacks': packs.toList()..sort()});
    });
  }

}

class RoomReaction {
  const RoomReaction(this.pack, this.sticker);
  final int pack;
  final int sticker;

  static RoomReaction? fromMessage(Map<String, dynamic> data) {
    if (data['kind'] != 'reaction') return null;
    final pack = data['reactionPack'];
    final sticker = data['reactionSticker'];
    if (pack is! int || pack < 1 || pack > RoomReactionService.packCount ||
        sticker is! int || sticker < 0 ||
        sticker >= RoomReactionService.stickersPerPack) {
      return null;
    }
    return RoomReaction(pack, sticker);
  }
}
