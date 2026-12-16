import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_gift_presence.dart';

void main() {
  final now = DateTime.utc(2026, 12, 16);
  bool eligible({
    String uid = 'member',
    int? seconds = 0,
    bool onMic = false,
    bool kicked = false,
  }) => isRoomGiftRecipient(
    uid: uid,
    senderUid: 'sender',
    lastSeenAt: seconds == null
        ? null
        : now.subtract(Duration(seconds: seconds)),
    now: now,
    hasMicSeat: onMic,
    kicked: kicked,
  );

  test('listeners expire after 45 seconds and reappear after refreshing', () {
    expect(eligible(seconds: 44), isTrue);
    expect(eligible(seconds: 45), isFalse);
    expect(eligible(seconds: null), isFalse);
    expect(eligible(), isTrue);
  });

  test('mic seats keep verified presence during brief heartbeat delays', () {
    expect(eligible(seconds: 46, onMic: true), isTrue);
    expect(eligible(seconds: 99, onMic: true), isTrue);
    expect(eligible(seconds: 100, onMic: true), isFalse);
    expect(eligible(seconds: null, onMic: true), isFalse);
  });

  test('senders and expelled members stay out of the recipients list', () {
    expect(eligible(uid: 'sender'), isFalse);
    expect(eligible(kicked: true, onMic: true), isFalse);
  });
}
