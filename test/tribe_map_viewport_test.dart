// ignore_for_file: deprecated_member_use

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/kingdom_camera_controls.dart';
import 'package:roqksa/widgets/tribe_map_viewport.dart';
import 'package:roqksa/widgets/tribe_map_navigation.dart';

void main() {
  test('kingdom coordinates locate the palace without moving it', () {
    const scene = Size.square(1260);
    expect(tribeMapGridPoint(scene, const Offset(55, 55)), const Offset(630, 630));
    expect(
      tribeMapGridPoint(scene, const Offset(110, 110)) -
          tribeMapGridPoint(scene, Offset.zero),
      const Offset(tribeMapWorldSize, tribeMapWorldSize),
    );
  });

  testWidgets('X and Y accept Arabic digits and the palace shortcut', (tester) async {
    final visits = <Offset>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: TribeCoordinateControls(onGo: visits.add),
    )));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '٢٣');
    await tester.enterText(fields.at(1), '٤١');
    await tester.tap(find.byTooltip('انتقال إلى الإحداثيات'));
    expect(visits, const [Offset(23, 41)]);
    await tester.tap(find.byTooltip('إحداثيات القصر X 55، Y 55'));
    expect(visits.last, const Offset(55, 55));
  });

  testWidgets('castle compass turns as the map moves', (tester) async {
    final controller = TransformationController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: TribeCastleCompass(
      transform: controller,
      viewport: const Size(200, 200),
      castle: const Offset(200, 100),
      onPressed: () {},
    ))));
    final reflection = find.descendant(
      of: find.byType(TribeCastleCompass),
      matching: find.byType(Transform),
    ).first;
    expect(tester.widget<Transform>(reflection).transform.entry(1, 0), closeTo(1, .001));
    controller.value = Matrix4.translationValues(-200, 0, 0);
    await tester.pump();
    expect(tester.widget<Transform>(reflection).transform.entry(1, 0), closeTo(-1, .001));
  });

  testWidgets('kingdom camera arrows keep physical directions in RTL', (tester) async {
    final directions = <Offset>[];
    final zooms = <double>[];
    var resets = 0;
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: Directionality(
        textDirection: TextDirection.rtl,
        child: KingdomCameraControls(
          onPan: directions.add,
          onZoom: zooms.add,
          onReset: () => resets++,
        ),
      ))),
    );

    final left = find.byTooltip('تحريك الكاميرا لليسار');
    final right = find.byTooltip('تحريك الكاميرا لليمين');
    expect(tester.getCenter(left).dx, lessThan(tester.getCenter(right).dx));
    await tester.tap(left);
    await tester.tap(right);
    await tester.tap(find.byTooltip('تحريك الكاميرا للأعلى'));
    await tester.tap(find.byTooltip('تحريك الكاميرا للأسفل'));
    await tester.tap(find.byTooltip('تكبير خريطة القلاع'));
    await tester.tap(find.byTooltip('تصغير خريطة القلاع'));
    await tester.tap(find.byTooltip('إعادة تمركز الخريطة'));

    expect(directions, const [
      Offset(-150, 0), Offset(150, 0), Offset(0, -150), Offset(0, 150),
    ]);
    expect(zooms.first, 1.3);
    expect(zooms.first * zooms.last, closeTo(1, .0001));
    expect(resets, 1);
  });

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

  test(
    'the map opens farther out and can zoom out below its opening scale',
    () {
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
      expect(matrix.getMaxScaleOnAxis(), closeTo(.8 * 768 / sceneSize, .0001));
      expect(
        tribeMapExplorationScale(viewport, sceneSize),
        closeTo(1.15 * 768 / sceneSize, .0001),
      );
      expect(topLeft.dx, lessThanOrEqualTo(0));
      expect(bottomRight.dx, greaterThanOrEqualTo(viewport.width));
      expect(topLeft.dy, closeTo(.1 * viewport.height, .0001));
      expect(bottomRight.dy, closeTo(.9 * viewport.height, .0001));
      final max = tribeMapCamera(
        viewport: viewport,
        sceneSize: sceneSize,
        worldPoint: const Offset(2100, 2100),
        screenPoint: viewport.center(Offset.zero),
        scale: 2.2 + tribeMapZoomStep,
      );
      expect(max.getMaxScaleOnAxis(), 2.2);
    },
  );

  testWidgets('portrait swipes pan in every direction when fully zoomed out', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const viewport = Size(390, 650);
    const sceneSize = 1260.0;
    final center = viewport.center(Offset.zero);
    final opening = tribeMapCamera(
      viewport: viewport,
      sceneSize: sceneSize,
      worldPoint: const Offset(630, 630),
      screenPoint: center,
      scale: 0,
    );
    final controller = TransformationController(opening.clone());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: TribeMapViewport(
          transform: controller,
          sceneSize: sceneSize,
          child: const SizedBox.expand(),
        ),
      ),
    );

    for (final direction in const [
      Offset(1, 0),
      Offset(-1, 0),
      Offset(0, 1),
      Offset(0, -1),
    ]) {
      controller.value = opening.clone();
      await tester.pump();
      for (var swipe = 0; swipe < 4; swipe++) {
        final drag = await tester.startGesture(center);
        await drag.moveBy(direction * 30);
        await drag.moveBy(direction * 170);
        await drag.up();
      }
      final movedX = controller.value.entry(0, 3) - opening.entry(0, 3);
      final movedY = controller.value.entry(1, 3) - opening.entry(1, 3);
      expect(
        movedX * direction.dx + movedY * direction.dy,
        greaterThan(direction.dx == 0 ? viewport.height : viewport.width),
      );
    }
  });

  test(
    'the world spans 3000000 units and permits a twenty-minute traverse',
    () {
      const viewport = Size(390, 650);
      const sceneSize = 1260.0;
      final center = viewport.center(Offset.zero);
      TransformationController camera(Offset point) => TransformationController(
        tribeMapCamera(
          viewport: viewport,
          sceneSize: sceneSize,
          worldPoint: point,
          screenPoint: center,
          scale: .75,
        ),
      );
      final west = camera(const Offset(-5000000, 630));
      final east = camera(const Offset(5000000, 630));
      final north = camera(const Offset(630, -5000000));
      final south = camera(const Offset(630, 5000000));
      addTearDown(west.dispose);
      addTearDown(east.dispose);
      addTearDown(north.dispose);
      addTearDown(south.dispose);

      final left = west.toScene(Offset.zero).dx;
      final right = east.toScene(const Offset(390, 0)).dx;
      expect(right - left, closeTo(3000000, .001));
      expect(
        south.toScene(const Offset(0, 650)).dy - north.toScene(Offset.zero).dy,
        closeTo(3000000, .001),
      );
      expect((right - left) / tribeMapTravelSpeed, closeTo(1200, .001));
      expect(
        tribeMapHorizontalDrag(900, .75, const Duration(milliseconds: 100)),
        closeTo(187.5, .001),
      );
      expect(
        tribeMapHorizontalDrag(-900, .75, const Duration(milliseconds: 100)),
        closeTo(-187.5, .001),
      );
    },
  );

  testWidgets('north and south stop only at the outer world limits', (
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
    for (final direction in const [Offset(0, -1), Offset(0, 1)]) {
      controller.value = tribeMapCamera(
        viewport: const Size(800, 600),
        sceneSize: 1500,
        worldPoint: const Offset(750, 750) + direction * tribeMapWorldSize,
        screenPoint: center,
        scale: 1,
      );
      final before = controller.value.clone();
      await tester.pump();
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(direction * -40);
      await gesture.moveBy(direction * -80);
      await gesture.up();
      expect(controller.value.entry(0, 3), closeTo(before.entry(0, 3), .0001));
      expect(controller.value.entry(1, 3), closeTo(before.entry(1, 3), .0001));
    }
  });

  testWidgets('repeated horizontal swipes travel past both original edges', (
    tester,
  ) async {
    final controller = TransformationController();
    addTearDown(controller.dispose);
    const scene = 1260.0;
    const viewport = Size(800, 600);
    final center = viewport.center(Offset.zero);
    final opening = tribeMapCamera(
      viewport: viewport,
      sceneSize: scene,
      worldPoint: const Offset(630, 630),
      screenPoint: center,
      scale: tribeMapExplorationScale(viewport, scene),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: TribeMapViewport(
          transform: controller,
          sceneSize: scene,
          child: const SizedBox.expand(),
        ),
      ),
    );

    for (final direction in const [-1.0, 1.0]) {
      controller.value = opening.clone();
      await tester.pump();
      for (var swipe = 0; swipe < 28; swipe++) {
        final drag = await tester.startGesture(center);
        await drag.moveBy(Offset(direction * 35, 0));
        await drag.moveBy(Offset(direction * 240, 0));
        await drag.up();
      }
      final worldX = controller.toScene(center).dx;
      if (direction < 0) {
        expect(worldX, greaterThan(scene * 2));
      } else {
        expect(worldX, lessThan(-scene * 2));
      }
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
    final expanded = controller.value.getMaxScaleOnAxis();
    expect(expanded, greaterThan(1.2));
    await first.moveTo(const Offset(300, 105));
    await second.moveTo(const Offset(300, 295));
    await tester.pump();
    expect(controller.value.getMaxScaleOnAxis(), lessThan(expanded));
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
