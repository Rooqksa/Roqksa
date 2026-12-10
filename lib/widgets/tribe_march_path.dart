import 'dart:ui';

class TribeMarchPath {
  TribeMarchPath(List<Offset> points) : points = List.unmodifiable(points) {
    for (var index = 1; index < this.points.length; index++) {
      _lengths.add(
        _lengths.last + (this.points[index] - this.points[index - 1]).distance,
      );
    }
  }

  final List<Offset> points;
  final _lengths = <double>[0];
  double get distance => _lengths.last;
  Offset get from => points.first;
  Offset get to => points.last;

  int _segment(double length) {
    for (var index = 1; index < _lengths.length - 1; index++) {
      if (_lengths[index] > length) return index;
    }
    return _lengths.length - 1;
  }

  Offset pointAt(double progress) {
    if (progress <= 0 || distance == 0) return from;
    if (progress >= 1) return to;
    final length = progress * distance;
    final index = _segment(length);
    final start = _lengths[index - 1];
    final span = _lengths[index] - start;
    return span == 0
        ? points[index]
        : Offset.lerp(
            points[index - 1],
            points[index],
            (length - start) / span,
          )!;
  }

  Offset directionAt(double progress) {
    if (distance == 0) return Offset.zero;
    final index = _segment(progress.clamp(0.0, .999999) * distance);
    final delta = points[index] - points[index - 1];
    return delta.distance == 0 ? Offset.zero : delta / delta.distance;
  }
}
