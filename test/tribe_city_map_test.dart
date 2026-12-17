// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_city_service.dart';
import 'package:roqksa/widgets/castle_reference_map.dart';
import 'package:roqksa/widgets/tribe_city_map.dart';
import 'package:roqksa/widgets/tribe_city_walk.dart';

void main() {
  testWidgets('castle illustration opens built and unbuilt sites', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    final clock = ValueNotifier(DateTime(2026));
    addTearDown(clock.dispose);
    final city = TribeCity.fromData({
      'levels': {'hall': 2, 'barracks': 1, 'academy': 1},
      'plots': {'academy': 0},
      'units': <String, int>{},
      'stock': {'food': 300, 'wood': 300, 'stone': 300},
    });
    final opened = <CityBuilding>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CastleReferenceMap(
            city: city,
            clock: clock,
            onBuilding: opened.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('ثكنة المشاة · مستوى 1'));
    await tester.tap(find.bySemanticsLabel('ميدان الرماية · غير مبني'));
    await tester.tap(find.bySemanticsLabel('المستشفى · غير مبني'));
    await tester.tap(find.bySemanticsLabel('مناجم الحديد · غير مبني'));
    await tester.tap(find.bySemanticsLabel('سور القلعة · غير مبني'));
    expect(opened, [
      CityBuilding.barracks,
      CityBuilding.archeryRange,
      CityBuilding.hospital,
      CityBuilding.ironMine,
      CityBuilding.wall,
    ]);

    expect(city.constructionPlot(CityBuilding.archeryRange), 1);
    expect(city.canUpgrade(CityBuilding.hospital, plot: 1), isFalse);
    expect(
      city.canUpgrade(
        CityBuilding.hospital,
        plot: city.constructionPlot(CityBuilding.hospital),
      ),
      isTrue,
    );
  });

  testWidgets('the city map can pan, zoom, reset, and select a building', (
    tester,
  ) async {
    final city = TribeCity.fromData({
      'levels': {for (final building in CityBuilding.values) building.name: 1},
      'units': {for (final unit in ArmyUnit.values) unit.name: 0},
      'stock': {'food': 300, 'wood': 300, 'stone': 300},
    });
    CityBuilding? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 380,
              height: 510,
              child: TribeCityMap(
                castle: 1,
                city: city,
                onBuilding: (building) => selected = building,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final map = find.byType(InteractiveViewer);
    final camera = tester
        .widget<InteractiveViewer>(map)
        .transformationController!;
    final initialScale = camera.value.getMaxScaleOnAxis();
    final initialX = camera.value.entry(0, 3);

    await tester.tap(find.text('قاعة المدينة · 1'));
    expect(selected, CityBuilding.hall);

    await tester.drag(map, const Offset(70, 25));
    await tester.pumpAndSettle();
    expect(camera.value.entry(0, 3), isNot(initialX));

    await tester.tap(find.byTooltip('تقريب'));
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), greaterThan(initialScale));

    await tester.tap(find.byTooltip('إبعاد'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إبعاد'));
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), lessThan(initialScale));

    await tester.tap(find.byTooltip('توسيط القلعة'));
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), closeTo(initialScale, 0.001));
    expect(camera.value.entry(0, 3), closeTo(initialX, 0.001));
  });

  testWidgets('opens the 3D walk, moves the camera, and returns to the map', (
    tester,
  ) async {
    final city = TribeCity.fromData({
      'levels': {for (final building in CityBuilding.values) building.name: 1},
      'units': {for (final unit in ArmyUnit.values) unit.name: 0},
      'stock': {'food': 300, 'wood': 300, 'stone': 300},
    });
    CityBuilding? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 380,
              height: 510,
              child: TribeCityMap(
                castle: 1,
                city: city,
                onBuilding: (building) => selected = building,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('تجوّل ثلاثي الأبعاد'));
    await tester.pumpAndSettle();
    expect(find.byType(TribeCityWalk), findsOneWidget);

    final forward = await tester.startGesture(
      tester.getCenter(find.byTooltip('تقدم')),
    );
    for (var i = 0; i < 48; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await forward.up();
    await tester.pumpAndSettle();

    final hall = find.text('قاعة المدينة · 1');
    final before = tester.getCenter(hall);
    final left = await tester.startGesture(
      tester.getCenter(find.byTooltip('يسار')),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await left.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(hall).dx, greaterThan(before.dx));
    await tester.tap(hall);
    expect(selected, CityBuilding.hall);

    await tester.tap(find.text('خريطة المدينة'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('royal map selects land and a building before construction', (
    tester,
  ) async {
    final city = TribeCity.fromData({
      'levels': {
        for (final building in CityBuilding.values)
          if (!building.expansion) building.name: 1,
      },
      'units': {for (final unit in ArmyUnit.values) unit.name: 0},
      'stock': {'food': 300, 'wood': 300, 'stone': 300},
    });
    (CityBuilding, int)? request;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              height: 500,
              child: TribeCityMap(
                castle: 4,
                royalInterior: true,
                city: city,
                onBuilding: (_) {},
                onBuild: (building, plot) => request = (building, plot),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final viewport = tester.getSize(find.byType(InteractiveViewer));
    final camera = viewer.transformationController!;
    final mapWidth = tester.getSize(find.byType(Image).first).width;
    expect(
      camera.value.getMaxScaleOnAxis() * mapWidth,
      greaterThanOrEqualTo(viewport.height),
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName.endsWith('royal-farm.webp'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('إبعاد'));
    await tester.pumpAndSettle();
    expect(
      camera.value.getMaxScaleOnAxis() * mapWidth,
      greaterThanOrEqualTo(viewport.height - .01),
    );
    expect(city.level(CityBuilding.academy), 0);
    expect(city.canUpgrade(CityBuilding.academy), isFalse);
    expect(city.canUpgrade(CityBuilding.academy, plot: 0), isTrue);
    expect(
      city.canUpgrade(CityBuilding.academy, plot: TribeCity.plotCount),
      isFalse,
    );
    await tester.tap(find.bySemanticsLabel('أرض للبناء 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأكاديمية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بناء'));
    expect(request, (CityBuilding.academy, 0));
    expect(tester.takeException(), isNull);
  });

  test(
    'training is capped at 50,000 and limited by wheat and other resources',
    () {
      TribeCity stocked(int wheat, int wood) => TribeCity.fromData({
        'levels': {
          for (final building in CityBuilding.values) building.name: 2,
        },
        'units': {for (final unit in ArmyUnit.values) unit.name: 0},
        'stock': {'food': wheat, 'wood': wood, 'stone': 200000},
      });
      expect(stocked(4000, 10000).maxTraining(ArmyUnit.infantry), 2000);
      expect(stocked(100000, 1000).maxTraining(ArmyUnit.infantry), 2000);
      expect(stocked(200000, 200000).maxTraining(ArmyUnit.infantry), 50000);
      expect(stocked(2, 1).maxTraining(ArmyUnit.infantry), 1);
    },
  );
}
