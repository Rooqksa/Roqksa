import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_world_service.dart';

void main() {
  final visibleAt = DateTime.utc(2026, 12, 15, 12);
  final expiresAt = visibleAt.add(const Duration(hours: 3));

  test('castle fire appears at impact and goes out three hours later', () {
    final fire = CastleFire(
      origin: 'attacker',
      sentAt: visibleAt.subtract(const Duration(minutes: 1)),
      startedAt: visibleAt.subtract(const Duration(seconds: 5)),
      battleVisibleAt: visibleAt,
      battleExpiresAt: expiresAt,
    );

    const tick = Duration(milliseconds: 1);
    expect(fire.activeAt(visibleAt.subtract(tick)), isFalse);
    expect(fire.activeAt(visibleAt), isTrue);
    expect(fire.activeAt(expiresAt.subtract(tick)), isTrue);
    expect(fire.activeAt(expiresAt), isFalse);
  });

  test('existing castle fires also expire three hours after becoming visible', () {
    final fire = CastleFire(
      origin: 'attacker',
      sentAt: visibleAt.subtract(const Duration(
        seconds: TribeMarch.attackTravelSeconds + TribeMarch.impactSeconds,
      )),
      startedAt: visibleAt,
    );

    expect(fire.visibleAt, visibleAt);
    expect(fire.expiresAt, expiresAt);
    expect(fire.activeAt(expiresAt), isFalse);
  });
}
