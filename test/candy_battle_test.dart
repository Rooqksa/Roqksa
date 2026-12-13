import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/games/candy_battle.dart';

void main() {
  test('a timed pass and bomb replay identically on each room client', () {
    final player = CandyBattle('matchID', 4);
    final spectator = CandyBattle('matchID', 4);
    const bomb = 27;
    final moves = [
      {'from': bomb, 'to': bomb, 'target': 3},
      {'pass': 1},
      {'from': 7, 'to': 8, 'target': 2},
    ];
    for (final move in moves) {
      player.replay(move);
      spectator.replay(move);
    }

    expect(player.health[3], lessThanOrEqualTo(700));
    expect(player.health.take(3), [1000, 1000, 1000]);
    expect(player.board, spectator.board);
    expect(player.health, spectator.health);
    expect(player.index, spectator.index);
    expect(player.turn, 3);
    expect(player.board, isNot(contains(-1)));
  });

  test('a match of four creates a bomb and only hits the chosen opponent', () {
    final game = CandyBattle('controlled board', 4);
    for (var i = 0; i < CandyBattle.cells; i++) {
      game.board[i] = (i ~/ CandyBattle.size * 2 + i % CandyBattle.size) % 6;
    }
    game.board[0] = game.board[1] = game.board[3] = game.board[10] = 4;
    expect(game.play(actor: 0, from: 10, to: 2, target: 2), isTrue);
    expect(game.board, contains(CandyBattle.bomb));
    expect(game.health[2], lessThanOrEqualTo(800));
    expect(game.health[1], 1000);
    expect(game.health[3], 1000);
  });

  test(
    'eliminated seats cannot damage a player and still consume a room turn',
    () {
      final game = CandyBattle('room', 2)..health[0] = 0;
      game.replay({'from': 27, 'to': 27, 'target': 1});
      expect(game.finished, isTrue);
      expect(game.health[1], 1000);
      expect(game.index, 0);

      final four = CandyBattle('room', 4)..health[0] = 0;
      four.replay({'from': 27, 'to': 27, 'target': 1});
      expect(four.health[1], 1000);
      expect(four.turn, 1);
      expect(four.board[27], CandyBattle.bomb);
    },
  );
}
