import 'dart:math' as math;

typedef CarromPoint = math.Point<double>;

class CarromShot {
  const CarromShot(this.x, this.dx, this.dy);
  factory CarromShot.fromMap(Map<String, dynamic> data) =>
      CarromShot(data['x'] as int, data['dx'] as int, data['dy'] as int);

  final int x;
  final int dx;
  final int dy;

  bool get skipped => x == 0;
  Map<String, int> toMap() => {'x': x, 'dx': dx, 'dy': dy};
}

enum CarromPieceKind {
  ivory,
  charcoal,
  queen,
  striker;

  double get radius => this == striker ? 12 : 8;
  int get points => this == queen
      ? 3
      : this == striker
      ? 0
      : 1;
}

class CarromPiece {
  CarromPiece(this.kind, this.position);
  final CarromPieceKind kind;
  CarromPoint position;
  CarromPoint velocity = const math.Point(0.0, 0.0);
  bool pocketed = false;
}

class RoomCarromGame {
  RoomCarromGame(int players, {this.seatSides = false})
    : scores = List.filled(players, 0) {
    // A hexagonal rack centred on the queen.
    var index = 0;
    for (var row = -2; row <= 2; row++) {
      final count = 5 - row.abs();
      for (var column = 0; column < count; column++) {
        final kind = row == 0 && column == 2
            ? CarromPieceKind.queen
            : index++ % 2 == 0
            ? CarromPieceKind.ivory
            : CarromPieceKind.charcoal;
        pieces.add(
          CarromPiece(
            kind,
            math.Point(
              size / 2 + (column - (count - 1) / 2) * 16.6,
              size / 2 + row * 14.4,
            ),
          ),
        );
      }
    }
    pieces.add(
      CarromPiece(CarromPieceKind.striker, const math.Point(160.0, baseline)),
    );
  }

  static const seatSidesVersion = 2;
  static const size = 320.0;
  static const baseline = 271.0;
  static const turnSeconds = 30;
  static const maxShots = 120;
  static const minX = 48;
  static const maxX = 272;
  static const maxPull = 72;
  static const stepTime = 1 / 120;
  static const pockets = <CarromPoint>[
    math.Point(19.0, 19.0),
    math.Point(301.0, 19.0),
    math.Point(19.0, 301.0),
    math.Point(301.0, 301.0),
  ];

  final bool seatSides;
  final List<int> scores;
  final pieces = <CarromPiece>[];
  int nextShot = 0;
  bool moving = false;
  int _steps = 0;
  bool _scratched = false;

  int get turn => nextShot % scores.length;
  bool get finished =>
      !moving &&
      (nextShot >= maxShots ||
          pieces.every((p) => p.kind == CarromPieceKind.striker || p.pocketed));
  CarromPiece get striker => pieces.last;

  bool get hasTeams => seatSides && scores.length == 4;

  int teamScore(int seat) =>
      hasTeams ? scores[seat] + scores[(seat + 2) % 4] : scores[seat];

  int _side(int seat) => !seatSides
      ? 0
      : scores.length == 2
      ? seat * 2
      : seat;

  static CarromPoint _rotate(CarromPoint vector, int quarters) =>
      switch (quarters % 4) {
        1 => math.Point(vector.y, -vector.x),
        2 => math.Point(-vector.x, -vector.y),
        3 => math.Point(-vector.y, vector.x),
        _ => vector,
      };

  static const _center = math.Point(size / 2, size / 2);

  CarromPoint _aroundCenter(CarromPoint position, int quarters) =>
      _center + _rotate(position - _center, quarters);

  CarromPoint viewPoint(CarromPoint position, {required int viewerSeat}) =>
      _aroundCenter(position, viewerSeat < 0 ? 0 : -_side(viewerSeat));

  CarromPoint viewStriker(double x, {required int viewerSeat}) => viewPoint(
    _aroundCenter(math.Point(x, baseline), _side(turn)),
    viewerSeat: viewerSeat,
  );

  void _advanceTurn() {
    nextShot++;
    striker.position = viewStriker(size / 2, viewerSeat: -1);
    striker.pocketed = false;
  }

  void start(CarromShot shot) {
    if (finished || moving) return;
    if (shot.skipped) {
      _advanceTurn();
      return;
    }
    striker.position = viewStriker(shot.x.toDouble(), viewerSeat: -1);
    var aim = math.Point(shot.dx.toDouble(), shot.dy.toDouble());
    if (seatSides && aim.magnitude > maxPull) {
      aim *= maxPull / aim.magnitude;
    }
    striker.velocity = _rotate(aim, _side(turn)) * 11.0;
    striker.pocketed = false;
    moving = true;
    _scratched = false;
    _steps = 0;
  }

  void replay(CarromShot shot) {
    start(shot);
    while (moving) step();
  }

  void step() {
    if (!moving) return;
    _steps++;
    for (final piece in pieces) {
      if (piece.pocketed) continue;
      piece.position += piece.velocity * stepTime;
      piece.velocity *= .990;
      if (pockets.any((pocket) => pocket.distanceTo(piece.position) < 14)) {
        piece.pocketed = true;
        piece.velocity = const math.Point(0.0, 0.0);
        if (piece.kind == CarromPieceKind.striker) {
          _scratched = true;
        } else {
          scores[turn] += piece.kind.points;
        }
        continue;
      }
      _bounce(piece);
    }
    for (var i = 0; i < pieces.length; i++) {
      if (pieces[i].pocketed) continue;
      for (var j = i + 1; j < pieces.length; j++) {
        if (!pieces[j].pocketed) _collide(pieces[i], pieces[j]);
      }
    }
    if (_steps < 480 &&
        pieces.any((p) => !p.pocketed && p.velocity.magnitude > 6))
      return;
    if (_scratched) scores[turn] = math.max(0, scores[turn] - 1);
    for (final piece in pieces) {
      piece.velocity = const math.Point(0.0, 0.0);
    }
    moving = false;
    _advanceTurn();
  }

  void _bounce(CarromPiece piece) {
    final point = piece.position;
    final velocity = piece.velocity;
    final radius = piece.kind.radius;
    final max = size - radius;
    piece.position = math.Point(
      point.x.clamp(radius, max).toDouble(),
      point.y.clamp(radius, max).toDouble(),
    );
    piece.velocity = math.Point(
      point.x < radius
          ? velocity.x.abs() * .84
          : point.x > max
          ? -velocity.x.abs() * .84
          : velocity.x,
      point.y < radius
          ? velocity.y.abs() * .84
          : point.y > max
          ? -velocity.y.abs() * .84
          : velocity.y,
    );
  }

  void _collide(CarromPiece a, CarromPiece b) {
    final delta = b.position - a.position;
    final distance = delta.magnitude;
    final diameter = a.kind.radius + b.kind.radius;
    if (distance >= diameter) return;
    final normal = distance > 0
        ? delta * (1 / distance)
        : const math.Point(1.0, 0.0);
    final offset = normal * ((diameter - distance) / 2);
    a.position -= offset;
    b.position += offset;
    final relative = a.velocity - b.velocity;
    final speed = relative.x * normal.x + relative.y * normal.y;
    if (speed <= 0) return;
    final impulse = normal * (.96 * speed);
    a.velocity -= impulse;
    b.velocity += impulse;
  }
}
