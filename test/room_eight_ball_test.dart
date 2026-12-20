import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/games/room_eight_ball.dart';

void main() {
  test(
    'a room break moves the rack and replay gives both phones the same board',
    () {
      final live = RoomEightBall();
      final remote = RoomEightBall();
      final initial = live.balls.skip(1).map((ball) => ball.position).toList();
      const shots = [
        {'dx': 1000, 'dy': 0},
        {'dx': -450, 'dy': 560},
        {'pass': 1},
      ];
      for (final shot in shots) {
        live.start(shot);
        while (live.moving) {
          live.step();
        }
        remote.replay(shot);
        expect(live.index, remote.index);
        expect(live.turn, remote.turn);
        expect(live.winner, remote.winner);
        expect(
          live.balls.map((ball) => ball.position),
          orderedEquals(remote.balls.map((ball) => ball.position)),
        );
        expect(
          live.balls.map((ball) => ball.pocketed),
          orderedEquals(remote.balls.map((ball) => ball.pocketed)),
        );
      }
      expect(
        live.balls.skip(1).map((ball) => ball.position),
        isNot(orderedEquals(initial)),
      );
    },
  );
}
