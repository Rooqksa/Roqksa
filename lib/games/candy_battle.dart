import 'dart:math' as math;

typedef CandyHit = ({int target, int amount});

/// The same board and health are reconstructed from the match ID and moves.
class CandyBattle {
  CandyBattle(String matchId, int players)
    : health = List.filled(players, maxHealth) {
    for (final unit in matchId.codeUnits) {
      _seed = (_seed * 131 + unit) % 65521;
    }
    _fillBoard(startingBomb: true);
  }

  static const size = 8;
  static const cells = size * size;
  static const bomb = 99;
  static const maxHealth = 1000;
  static const seconds = 90;
  static const turnSeconds = 12;
  static const roomVersion = 2;

  final List<int> health;
  final board = List<int>.filled(cells, -1);
  int _seed = 1;
  int index = 0;
  int combo = 0;
  CandyHit? lastHit;
  int hitCount = 0;

  int get turn => index % health.length;
  bool get finished => health.where((hp) => hp > 0).length <= 1 || index >= 120;

  static bool adjacent(int a, int b) =>
      (a ~/ size - b ~/ size).abs() + (a % size - b % size).abs() == 1;

  int _nextCandy() {
    _seed = (_seed * 25173 + 13849) % 65521;
    return _seed % 6;
  }

  void _fillBoard({required bool startingBomb}) {
    for (var i = 0; i < cells; i++) {
      int type;
      do {
        type = _nextCandy();
      } while ((i % size >= 2 &&
              board[i - 1] == type &&
              board[i - 2] == type) ||
          (i >= size * 2 &&
              board[i - size] == type &&
              board[i - size * 2] == type));
      board[i] = type;
    }
    if (startingBomb || !_canMove()) board[3 * size + 3] = bomb;
  }

  int? opponent(int actor, [int? preferred]) {
    if (preferred != null &&
        preferred >= 0 &&
        preferred < health.length &&
        preferred != actor &&
        health[preferred] > 0) {
      return preferred;
    }
    for (var i = 1; i < health.length; i++) {
      final candidate = (actor + i) % health.length;
      if (health[candidate] > 0) return candidate;
    }
    return null;
  }

  bool validMove(int from, int to) {
    if (from < 0 || from >= cells || to < 0 || to >= cells) return false;
    if (from == to) return board[from] == bomb;
    if (!adjacent(from, to)) return false;
    if (board[from] == bomb || board[to] == bomb) return true;
    if (board[from] == board[to]) return false;
    _swap(from, to);
    final matching = _matches().removed.isNotEmpty;
    _swap(from, to);
    return matching;
  }

  bool _canMove() {
    for (var i = 0; i < cells; i++) {
      if (board[i] == bomb ||
          (i % size < size - 1 && validMove(i, i + 1)) ||
          (i < cells - size && validMove(i, i + size))) {
        return true;
      }
    }
    return false;
  }

  void _swap(int from, int to) {
    final type = board[from];
    board[from] = board[to];
    board[to] = type;
  }

  /// A bad or inactive player's action costs their room turn and deals no damage.
  void replay(Map<dynamic, dynamic> action) {
    if (finished) return;
    final actor = turn;
    final from = action['from'];
    final to = action['to'];
    final target = action['target'];
    if (from is int && to is int && target is int) {
      play(actor: actor, from: from, to: to, target: target);
    }
    index++;
  }

  bool play({
    required int actor,
    required int from,
    required int to,
    required int target,
  }) {
    if (finished || health[actor] == 0 || !validMove(from, to)) return false;
    final victim = opponent(actor, target);
    if (victim == null) return false;

    combo = 0;
    var damage = 0;
    final bombs = <int>{
      if (board[from] == bomb) to,
      if (board[to] == bomb) from,
    };
    _swap(from, to);
    if (bombs.isNotEmpty) {
      combo++;
      damage += 300 * _explode(bombs);
      _refill();
    }
    // Bound cascade processing when replaying long room histories.
    for (var cascade = 0; cascade < 30; cascade++) {
      final matches = _matches();
      if (matches.removed.isEmpty) break;
      combo++;
      damage += matches.removed.length * 50 * combo;
      for (final cell in matches.removed) {
        board[cell] = -1;
      }
      for (final cell in matches.bombs) {
        board[cell] = bomb;
      }
      _refill();
    }
    if (_matches().removed.isNotEmpty || !_canMove())
      _fillBoard(startingBomb: false);
    hit(victim, damage);
    return true;
  }

  int _explode(Set<int> pending) {
    final exploded = <int>{};
    while (pending.isNotEmpty) {
      final center = pending.first;
      pending.remove(center);
      if (!exploded.add(center)) continue;
      final row = center ~/ size;
      final column = center % size;
      for (
        var r = math.max(0, row - 1);
        r <= math.min(size - 1, row + 1);
        r++
      ) {
        for (
          var c = math.max(0, column - 1);
          c <= math.min(size - 1, column + 1);
          c++
        ) {
          final cell = r * size + c;
          if (board[cell] == bomb && !exploded.contains(cell))
            pending.add(cell);
          board[cell] = -1;
        }
      }
    }
    return exploded.length;
  }

  ({Set<int> removed, Set<int> bombs}) _matches() {
    final removed = <int>{};
    final bombs = <int>{};
    for (final vertical in [false, true]) {
      for (var line = 0; line < size; line++) {
        int cell(int position) =>
            vertical ? position * size + line : line * size + position;
        var start = 0;
        while (start < size) {
          final type = board[cell(start)];
          var end = start + 1;
          while (end < size && board[cell(end)] == type) {
            end++;
          }
          if (type >= 0 && type != bomb && end - start >= 3) {
            for (var i = start; i < end; i++) {
              removed.add(cell(i));
            }
            if (end - start >= 4) bombs.add(cell(start + 1));
          }
          start = end;
        }
      }
    }
    return (removed: removed, bombs: bombs);
  }

  void _refill() {
    for (var c = 0; c < size; c++) {
      var write = size - 1;
      for (var read = size - 1; read >= 0; read--) {
        final type = board[read * size + c];
        if (type >= 0) {
          board[write * size + c] = type;
          write--;
        }
      }
      for (; write >= 0; write--) {
        board[write * size + c] = _nextCandy();
      }
    }
  }

  void hit(int target, int damage) {
    final amount = math.min(health[target], damage);
    if (amount <= 0) return;
    health[target] -= amount;
    lastHit = (target: target, amount: amount);
    hitCount++;
  }
}
