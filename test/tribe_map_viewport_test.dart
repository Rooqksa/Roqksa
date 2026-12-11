import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_map_viewport.dart';

void main() {
  test('pan and zoom keep the world anchor under the focal point', () {
    const world = Offset(1400, 2100);
    const screen = Offset(120, 180);
    final controller = TransformationController(
      tribeMapCamera(
        viewport: const Size(390, 768),
        sceneSize: 4200,
        worldPoint: world,
        screenPoint: screen,
        scale: .5,
      ),
    );
    addTearDown(controller.dispose);
    expect((controller.toScene(screen) - world).distance, lessThan(.0001));
    expect(controller.value.getMaxScaleOnAxis(), closeTo(.5, .0001));
  });

  test('the map always covers a portrait viewport at minimum zoom', () {
    const viewport = Size(390, 768);
    const sceneSize = 4200.0;
    final matrix = tribeMapCamera(
      viewport: viewport,
      sceneSize: sceneSize,
      worldPoint: const Offset(2100, 2100),
      screenPoint: viewport.center(Offset.zero),
      scale: 0,
    );
    final topLeft = MatrixUtils.transformPoint(matrix, Offset.zero);
    final bottomRight = MatrixUtils.transformPoint(
      matrix,
      const Offset(sceneSize, sceneSize),
    );
    expect(matrix.getMaxScaleOnAxis(), closeTo(768 / sceneSize, .0001));
    expect(topLeft.dx, lessThanOrEqualTo(0));
    expect(topLeft.dy, closeTo(0, .0001));
    expect(bottomRight.dx, greaterThanOrEqualTo(viewport.width));
    expect(bottomRight.dy, closeTo(viewport.height, .0001));
  });

  testWidgets('dragging toward any edge never reveals another tile', (
    tester,
  ) async {
    final controller = TransformationController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: TribeMapViewport(
          transform: controller,
          sceneSize: 1500,
          child: const SizedBox.expand(),
        ),
      ),
    );
    const center = Offset(400, 300);
    for (final direction in [
      const Offset(-1, 0),
      const Offset(1, 0),
      const Offset(0, -1),
      const Offset(0, 1),
    ]) {
      controller.value = tribeMapCamera(
        viewport: const Size(800, 600),
        sceneSize: 1500,
        worldPoint: const Offset(750, 750) + direction * 2400,
        screenPoint: center,
        scale: 1,
      );
      final before = controller.value.clone();
      await tester.pump();
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(direction * -40);
      await gesture.moveBy(direction * -80);
      await gesture.up();
      expect(controller.value.storage, before.storage);
    }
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

    controller.value = tribeMapCamera(
      viewport: const Size(800, 600),
      sceneSize: 1500,
      worldPoint: const Offset(522, 422),
      screenPoint: const Offset(100, 100),
      scale: .75,
    );
    await tester.pump();
    await tester.tapAt(const Offset(100, 100), kind: PointerDeviceKind.touch);
    expect(taps, 1);
  });
}
