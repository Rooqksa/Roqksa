import 'dart:math' as math;
import 'dart:ui';

class TribeMarchPath {
  const TribeMarchPath(this.from, this.to);

  final Offset from;
  final Offset to;

  Offset get _delta => to - from;
  double get distance => _delta.distance;
  double get _bend => math.min(distance * .12, 55);

  Offset get _normal {
    final length = distance;
    return length == 0 ? Offset.zero : Offset(-_delta.dy, _delta.dx) / length;
  }

  Offset pointAt(double progress) {
    if (progress <= 0) return from;
    if (progress >= 1) return to;
    return from +
        _delta * progress +
        _normal * (_bend * math.sin(math.pi * progress));
  }

  Offset directionAt(double progress) {
    final tangent =
        _delta +
        _normal * (_bend * math.pi * math.cos(math.pi * progress.clamp(0, 1)));
    final length = tangent.distance;
    return length == 0 ? Offset.zero : tangent / length;
  }
}
