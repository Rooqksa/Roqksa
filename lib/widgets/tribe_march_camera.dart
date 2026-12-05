import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Aligns the ground with the route and compresses its depth axis for the
/// rear 2.5D view. The interface remains in screen coordinates.
Matrix4 tribeMarchCameraTransform({
  required Offset center,
  required Offset screenCenter,
  required double scale,
  required double angle,
  required double depth,
}) {
  final matrix = Matrix4.diagonal3Values(scale, scale * depth, scale)
    ..rotateZ(angle);
  final position = MatrixUtils.transformPoint(matrix, center);
  return matrix..setTranslationRaw(
    screenCenter.dx - position.dx,
    screenCenter.dy - position.dy,
    0,
  );
}

/// Cancels pitch and heading for an upright sprite anchored to the ground.
Matrix4 tribeMarchBillboard(Matrix4 camera) {
  final scale = camera.getMaxScaleOnAxis();
  final ground = camera.clone()..setTranslationRaw(0, 0, 0);
  return Matrix4.inverted(ground) *
      Matrix4.diagonal3Values(scale, scale, scale);
}

double tribeMarchCameraAngle(Offset direction) =>
    -math.pi / 2 - direction.direction;

double tribeMarchAngleDelta(double current, double target) =>
    math.atan2(math.sin(target - current), math.cos(target - current));
