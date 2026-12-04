import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_march_path.dart';

void main() {
  test('travel, drawing and camera share a curve anchored to both castles', () {
    const route = TribeMarchPath(Offset(40, 70), Offset(380, 70));

    expect(route.pointAt(-1), route.from);
    expect(route.pointAt(1.5), route.to);
    expect(route.pointAt(.5).dx, 210);
    expect(route.pointAt(.5).dy, greaterThan(70));
    expect(route.directionAt(.15).dy, greaterThan(0));
    expect(route.directionAt(.85).dy, lessThan(0));
    expect(route.directionAt(.5).distance, closeTo(1, .00001));
  });

  test('a route with coincident markers has a stable position', () {
    const route = TribeMarchPath(Offset(90, 90), Offset(90, 90));

    expect(route.pointAt(.5), const Offset(90, 90));
    expect(route.directionAt(.5), Offset.zero);
  });
}
