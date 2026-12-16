const roomPresenceHeartbeatInterval = Duration(seconds: 10);
const roomGiftListenerGrace = Duration(seconds: 45);
const roomGiftMicGrace = Duration(seconds: 100);

bool isRoomGiftRecipient({
  required String uid,
  required String? senderUid,
  required DateTime? lastSeenAt,
  required DateTime now,
  required bool hasMicSeat,
  required bool kicked,
}) {
  if (uid == senderUid || kicked || lastSeenAt == null) return false;
  final grace = hasMicSeat ? roomGiftMicGrace : roomGiftListenerGrace;
  return now.difference(lastSeenAt) < grace;
}
