import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_map_viewport.dart';

void main() {
  test('pan and zoom keep the world anchor under the focal point', () {
    const world = Offset(1400, -2100);
    const screen = Offset(120, 180);
    final controller = TransformationController(
      tribeMapTransform(worldPoint: world, screenPoint: screen, scale: .5),
    );
    addTearDown(controller.dispose);
    expect((controller.toScene(screen) - world).distance, lessThan(.0001));
    expect(controller.value.getMaxScaleOnAxis(), closeTo(.5, .0001));
  });

  test('overview fits the whole map on a small portrait screen', () {
    const viewport = Size(390, 768);
    const sceneSize = 4200.0;
    final matrix = tribeMapOverview(
      viewport: viewport,
      sceneSize: sceneSize,
      topOverlay: 145,
    );
    final topLeft = MatrixUtils.transformPoint(matrix, Offset.zero);
    final bottomRight = MatrixUtils.transformPoint(
      matrix,
      const Offset(sceneSize, sceneSize),
    );
    expect(matrix.getMaxScaleOnAxis(), lessThan(tribeMapMinScale));
    expect(topLeft.dx, greaterThanOrEqualTo(90));
    expect(topLeft.dy, greaterThanOrEqualTo(145));
    expect(bottomRight.dx, lessThanOrEqualTo(375.001));
    expect(bottomRight.dy, lessThanOrEqualTo(706.001));
  });

  test('a long drag cannot move the whole map off screen', () {
    const sceneSize = 1260.0;
    final matrix = tribeMapKeepVisible(
      tribeMapTransform(
        worldPoint: Offset.zero,
        screenPoint: const Offset(-8000, 8000),
        scale: .24,
      ),
      const Size(390, 768),
      sceneSize,
    );
    final bottomRight = MatrixUtils.transformPoint(
      matrix,
      const Offset(sceneSize, sceneSize),
    );
    expect(bottomRight.dx, greaterThan(100));
    expect(matrix.entry(1, 3), lessThan(650));
  });

  testWidgets('map pans and pinches without rotating', (tester) async {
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
    expect(controller.value.entry(0, 1), 0);
    expect(controller.value.entry(1, 0), 0);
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
    );
    await tester.pump();
    await tester.tapAt(const Offset(100, 100), kind: PointerDeviceKind.touch);
    expect(taps, 1);
  });
}
