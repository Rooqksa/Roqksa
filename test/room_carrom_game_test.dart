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
