// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_city_service.dart';
import 'package:roqksa/widgets/tribe_city_map.dart';

void main() {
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
}
