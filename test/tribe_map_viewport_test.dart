import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_map_viewport.dart';

void main() {
  test('rotation and zoom keep the world anchor under the focal point', () {
    const world = Offset(1400, -2100);
    const screen = Offset(120, 180);
    final controller = TransformationController(
      tribeMapTransform(worldPoint: world, screenPoint: screen, scale: .5, angle: math.pi / 2),
    );
    addTearDown(controller.dispose);
    expect((controller.toScene(screen) - world).distance, lessThan(.0001));
    expect(controller.value.getMaxScaleOnAxis(), closeTo(.5, .0001));
    final rotated = MatrixUtils.transformPoint(controller.value, world + const Offset(100, 0));
    expect((rotated - (screen + const Offset(0, 50))).distance, lessThan(.0001));
  });

  test('initial overview fits the castle and neighboring markers', () {
    const viewport = Size(390, 768);
    const home = Offset(1000, 1000);
    const neighbors = [
      Offset(660, 1000),
      Offset(1340, 1000),
      Offset(1000, 660),
    ];
    final matrix = tribeMapOverview(
      viewport: viewport,
      home: home,
      neighbors: neighbors,
      topOverlay: 145,
    );
    expect(matrix.getMaxScaleOnAxis(), lessThan(1));
    for (final castle in [home, ...neighbors]) {
      final point = MatrixUtils.transformPoint(matrix, castle);
      expect(point.dx, inInclusiveRange(90, 372));
      expect(point.dy, inInclusiveRange(145, 704));
    }
    expect(matrix.entry(1, 0), 0);
    expect(matrix.entry(0, 1), 0);
  });

  testWidgets('map pans freely and rotates and zooms with two fingers', (tester) async {
    final controller = TransformationController();
    addTearDown(controller.dispose);
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: TribeMapViewport(
          transform: controller,
          sceneSize: 1500,
          child: Stack(
            children: [
              Positioned(
                left: 510,
                top: 410,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: const SizedBox.square(dimension: 24),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final drag = await tester.startGesture(const Offset(300, 260));
    await drag.moveBy(const Offset(40, 45));
    await drag.moveBy(const Offset(-80, -70));
    await drag.up();
    await tester.pump();
    expect(controller.value.entry(0, 3), lessThan(0));
    expect(controller.value.entry(1, 3), lessThan(0));

    final first = await tester.startGesture(const Offset(200, 200));
    final second = await tester.startGesture(const Offset(400, 200));
    await first.moveTo(const Offset(225, 120));
    await second.moveTo(const Offset(375, 280));
    await first.moveTo(const Offset(300, 100));
    await second.moveTo(const Offset(300, 300));
    await tester.pump();
    expect(tribeMapAngle(controller.value), closeTo(math.pi / 2, .1));
    await first.moveTo(const Offset(300, 50));
    await second.moveTo(const Offset(300, 350));
    await tester.pump();
    expect(controller.value.getMaxScaleOnAxis(), greaterThan(1.2));
    await first.up();
    await second.up();

    controller.value = tribeMapTransform(
      worldPoint: const Offset(522, 422),
      screenPoint: const Offset(100, 100),
      scale: .75,
      angle: math.pi / 3,
    );
    await tester.pump();
    await tester.tapAt(const Offset(100, 100), kind: PointerDeviceKind.touch);
    expect(taps, 1);
  });

}
