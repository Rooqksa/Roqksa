import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_map_viewport.dart';

void main() {
  test('zoom keeps the world anchor under the focal point', () {
    const world = Offset(1400, -2100);
    const screen = Offset(120, 180);
    final controller = TransformationController(
      tribeMapTransform(worldPoint: world, screenPoint: screen, scale: .5),
    );
    addTearDown(controller.dispose);
    expect((controller.toScene(screen) - world).distance, lessThan(.0001));
    expect(controller.value.getMaxScaleOnAxis(), closeTo(.5, .0001));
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

  testWidgets('map pans and zooms without rotating', (tester) async {
    final controller = TransformationController();
    addTearDown(controller.dispose);
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: TribeMapViewport(
          transform: controller,
          sceneSize: 1500,
          onInteractionStart: () {},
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

  testWidgets(
    'following delegates drag and pinch without stopping the camera',
    (tester) async {
      final controller = TransformationController();
      addTearDown(controller.dispose);
      final gestures = <({Offset orbitDelta, double zoomFactor})>[];
      var stopped = false;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: TribeMapViewport(
            transform: controller,
            sceneSize: 1500,
            onInteractionStart: () => stopped = true,
            onFollowGesture: gestures.add,
            child: const SizedBox.expand(),
          ),
        ),
      );

      final drag = await tester.startGesture(const Offset(310, 290));
      await drag.moveBy(const Offset(40, 45));
      await drag.moveBy(const Offset(85, -38));
      await drag.up();
      expect(
        gestures.any((g) => g.orbitDelta.dx > 0 && g.orbitDelta.dy < 0),
        isTrue,
      );
      expect(gestures.every((g) => g.zoomFactor == 1), isTrue);

      gestures.clear();
      final first = await tester.startGesture(const Offset(245, 275));
      final second = await tester.startGesture(const Offset(395, 275));
      await first.moveBy(const Offset(-28, 0));
      await second.moveBy(const Offset(30, 0));
      await first.moveBy(const Offset(-31, 0));
      await second.moveBy(const Offset(33, 0));
      await first.up();
      await second.up();
      expect(gestures.any((g) => g.zoomFactor > 1), isTrue);
      expect(gestures.every((g) => g.orbitDelta == Offset.zero), isTrue);
      expect(controller.value.isIdentity(), isTrue);
      expect(stopped, isFalse);
    },
  );
}
