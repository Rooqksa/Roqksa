import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/games/room_carrom_game.dart';

void main() {
  test('replicas replay the same shots, board positions and turn order', () {
    final shots = [
      const CarromShot(160, 0, -65),
      const CarromShot(110, 12, -45),
      const CarromShot(0, 0, 0),
      const CarromShot(220, -21, -62),
    ];
    final first = RoomCarromGame(4);
    final second = RoomCarromGame(4);
    for (final (i, shot) in shots.indexed) {
      expect(first.turn, i);
      first.replay(shot);
      second.start(shot);
      while (second.moving) {
        second.step();
      }
    }
    expect(first.turn, 0);
    expect(first.scores, second.scores);
    expect(
      first.pieces.map((p) => (p.position, p.pocketed)),
      second.pieces.map((p) => (p.position, p.pocketed)),
    );
  });

  test('new four-player tables shoot from all four sides', () {
    final game = RoomCarromGame(4, seatSides: true);
    const sides = [
      math.Point(160.0, 271.0),
      math.Point(271.0, 160.0),
      math.Point(160.0, 49.0),
      math.Point(49.0, 160.0),
    ];
    for (final (seat, position) in sides.indexed) {
      expect(game.striker.position, position);
      expect(game.viewStriker(160, viewerSeat: seat), sides[0]);
      game.start(const CarromShot(160, 0, -45));
      expect(game.striker.position, position);
      final shotVelocity = game.striker.velocity;
      final inward = const math.Point(160.0, 160.0) - position;
      expect(
        shotVelocity.x * inward.x + shotVelocity.y * inward.y,
        greaterThan(0),
      );
      while (game.moving) {
        game.step();
      }
    }
    expect(game.turn, 0);
    game.scores.setAll(0, [2, 7, 9, 1]);
    expect([for (var i = 0; i < 4; i++) game.teamScore(i)], [11, 8, 11, 8]);
  });

  test(
    'two-player tables switch sides while legacy tables keep their replay',
    () {
      final game = RoomCarromGame(2, seatSides: true);
      final legacy = RoomCarromGame(2);
      const pass = CarromShot(0, 0, 0);
      game.replay(pass);
      legacy.replay(pass);
      expect(game.striker.position, const math.Point(160.0, 49.0));
      expect(
        game.viewStriker(160, viewerSeat: 1),
        const math.Point(160.0, 271.0),
      );
      expect(
        legacy.viewStriker(160, viewerSeat: 1),
        const math.Point(160.0, 271.0),
      );
    },
  );

  test('a pocketed queen scores three and a scratched striker deducts one', () {
    final game = RoomCarromGame(2);
    for (final piece in game.pieces) {
      if (piece.kind != CarromPieceKind.striker) piece.pocketed = true;
    }
    final queen = game.pieces.firstWhere(
      (piece) => piece.kind == CarromPieceKind.queen,
    );
    final extra = game.pieces.firstWhere(
      (piece) => piece.kind == CarromPieceKind.ivory,
    );
    extra.pocketed = false;
    extra.position = const math.Point(240.0, 130.0);
    queen.pocketed = false;
    queen.position = const math.Point(19.0, 19.0);
    game.start(const CarromShot(160, 0, -40));
    game.striker.position = const math.Point(19.0, 19.0);
    game.step();
    while (game.moving) {
      game.step();
    }
    expect(queen.pocketed, true);
    expect(game.scores, [2, 0]);
    expect(game.turn, 1);
  });
}
