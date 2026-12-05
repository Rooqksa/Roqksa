import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_march_camera.dart';

void main() {
  test('the army heads up the screen from any route bearing', () {
    const army = Offset(380, -130);
    const screenCenter = Offset(180, 300);
    for (final heading in [
      const Offset(1, 0),
      const Offset(0, 1),
      const Offset(-1, 0),
      const Offset(0, -1),
      const Offset(.6, .8),
    ]) {
      final camera = tribeMarchCameraTransform(
        center: army + heading * 100,
        screenCenter: screenCenter,
        scale: 2,
        angle: tribeMarchCameraAngle(heading),
        depth: .62,
      );
      final at = MatrixUtils.transformPoint(camera, army);
      final ahead = MatrixUtils.transformPoint(camera, army + heading * 100);
      expect(ahead.dx, closeTo(screenCenter.dx, .001));
      expect(ahead.dy, closeTo(screenCenter.dy, .001));
      expect(at.dx, closeTo(ahead.dx, .001));
      expect(at.dy, greaterThan(ahead.dy));
      final billboard = camera * tribeMarchBillboard(camera);
      final imageUp = MatrixUtils.transformPoint(
        billboard,
        const Offset(0, -1),
      );
      final anchor = MatrixUtils.transformPoint(billboard, Offset.zero);
      expect(imageUp.dx, closeTo(anchor.dx, .001));
      expect(imageUp.dy - anchor.dy, closeTo(-2, .001));
    }
  });

  test('heading transitions cross the angle seam by the shortest turn', () {
    expect(
      tribeMarchAngleDelta(math.pi - .1, -math.pi + .1),
      closeTo(.2, .001),
    );
  });
}
