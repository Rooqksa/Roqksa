import 'dart:math' as math;

typedef PoolPoint = math.Point<double>;

class PoolBall {
  PoolBall(this.number, this.position);

  final int number;
  PoolPoint position;
  PoolPoint velocity = const math.Point(0.0, 0.0);
  bool pocketed = false;
}

class RoomEightBall {
  RoomEightBall() {
    balls.add(PoolBall(0, _cueStart));
    const rack = [1, 9, 2, 10, 8, 3, 11, 4, 12, 5, 6, 13, 7, 14, 15];
    var index = 0;
    for (var row = 0; row < 5; row++) {
      for (var column = 0; column <= row; column++) {
        balls.add(
          PoolBall(
            rack[index++],
            math.Point(
              455.0 + row * 18.2,
              height / 2 + (column - row / 2) * 21,
            ),
          ),
        );
      }
    }
  }

  static const width = 640.0;
  static const height = 344.0;
  static const rail = 21.0;
  static const radius = 10.0;
  static const pocketRadius = 19.0;
  static const _cueStart = math.Point(171.0, height / 2);
  static const stepTime = 1 / 120;
  static const _stopped = math.Point(0.0, 0.0);
  static const pockets = [
    math.Point(rail, rail),
    math.Point(width / 2, rail),
    math.Point(width - rail, rail),
    math.Point(rail, height - rail),
    math.Point(width / 2, height - rail),
    math.Point(width - rail, height - rail),
  ];

  final balls = <PoolBall>[];
  int index = 0;
  int? winner;
  bool moving = false;
  int _steps = 0;
  final _pocketedThisShot = <int>[];

  PoolBall get cue => balls.first;
  int get turn => index % 2;
  bool get finished => winner != null || (!moving && index >= 120);

  int remaining(int seat) => balls
      .where(
        (ball) =>
            !ball.pocketed &&
            (seat == 0
                ? ball.number >= 1 && ball.number <= 7
                : ball.number >= 9),
      )
      .length;

  void start(Map action) {
    if (finished || moving) return;
    if (action['pass'] == 1) {
      index++;
      return;
    }
    var shot = math.Point(
      (action['dx'] as num).toDouble(),
      (action['dy'] as num).toDouble(),
    );
    if (shot.magnitude > 1000) shot *= 1000 / shot.magnitude;
    cue.velocity = shot * 1.1;
    _pocketedThisShot.clear();
    _steps = 0;
    moving = true;
  }

  void replay(Map action) {
    start(action);
    while (moving) {
      step();
    }
  }

  void step() {
    if (!moving) return;
    for (final ball in balls) {
      if (ball.pocketed) continue;
      ball.position += ball.velocity * stepTime;
      if (pockets.any(
        (center) => ball.position.distanceTo(center) < pocketRadius,
      )) {
        ball.pocketed = true;
        ball.velocity = _stopped;
        _pocketedThisShot.add(ball.number);
        continue;
      }
      final x = ball.position.x
          .clamp(rail + radius, width - rail - radius)
          .toDouble();
      final y = ball.position.y
          .clamp(rail + radius, height - rail - radius)
          .toDouble();
      ball.velocity =
          math.Point(
            x == ball.position.x ? ball.velocity.x : -ball.velocity.x * .82,
            y == ball.position.y ? ball.velocity.y : -ball.velocity.y * .82,
          ) *
          .986;
      ball.position = math.Point(x, y);
      if (ball.velocity.magnitude < 6) ball.velocity = _stopped;
    }

    for (var i = 0; i < balls.length; i++) {
      final a = balls[i];
      if (a.pocketed) continue;
      for (var j = i + 1; j < balls.length; j++) {
        final b = balls[j];
        if (!b.pocketed) _collide(a, b);
      }
    }

    if (++_steps >= 1000 || balls.every((ball) => ball.velocity == _stopped)) {
      _finish();
    }
  }

  void _collide(PoolBall a, PoolBall b) {
    final offset = b.position - a.position;
    final distance = offset.magnitude;
    if (distance >= 2 * radius) return;
    final normal = distance == 0
        ? const math.Point(1.0, 0.0)
        : offset * (1 / distance);
    final separation = normal * ((2 * radius - distance) / 2);
    a.position -= separation;
    b.position += separation;
    final speed = a.velocity - b.velocity;
    final closing = speed.x * normal.x + speed.y * normal.y;
    if (closing <= 0) return;
    final impulse = normal * (closing * .96);
    a.velocity -= impulse;
    b.velocity += impulse;
  }

  void _finish() {
    if (_pocketedThisShot.contains(8)) {
      winner = cue.pocketed || remaining(turn) != 0 ? 1 - turn : turn;
    }
    if (cue.pocketed) {
      for (var y = 48; y <= height - 48; y += 21) {
        if (_placeCue(math.Point(_cueStart.x, y.toDouble()))) break;
      }
      if (cue.pocketed) _placeCue(_cueStart);
      // At most 15 balls can block the wider reserve grid.
      for (var x = 50; cue.pocketed && x < width - 50; x += 25) {
        for (var y = 50; cue.pocketed && y < height - 50; y += 25) {
          _placeCue(math.Point(x.toDouble(), y.toDouble()));
        }
      }
    }
    for (final ball in balls) {
      ball.velocity = _stopped;
    }
    moving = false;
    index++;
  }

  bool _placeCue(PoolPoint position) {
    if (balls
        .skip(1)
        .any(
          (ball) =>
              !ball.pocketed &&
              ball.position.distanceTo(position) < 2 * radius + 1,
        ))
      return false;
    cue.position = position;
    cue.pocketed = false;
    return true;
  }
}
