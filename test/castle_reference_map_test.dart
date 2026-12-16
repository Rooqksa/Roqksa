// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_city_service.dart';
import 'package:roqksa/widgets/castle_reference_map.dart';

void main() {
  testWidgets('unbuilt landmarks select their building on the new castle map', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    final clock = ValueNotifier(DateTime(2026));
    addTearDown(clock.dispose);
    final city = TribeCity.fromData({
      'levels': {'hall': 1},
      'units': <String, int>{},
      'stock': {'food': 300, 'wood': 300, 'stone': 300},
    });
    final selections = <CityBuilding>[];
    var directoryOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 380,
              height: 540,
              child: CastleReferenceMap(
                city: city,
                clock: clock,
                onBuilding: selections.add,
                onLandmark: (_) {},
                onBuildings: () => directoryOpened = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('برج المراقبة · غير مبني'));
    await tester.tap(find.bySemanticsLabel('السوق · غير مبني'));
    expect(selections, [CityBuilding.watchtower, CityBuilding.market]);

    await tester.tap(find.text('كل المباني'));
    expect(directoryOpened, isTrue);

    final camera = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    expect(camera.value.getMaxScaleOnAxis(), 1);
    await tester.tap(find.byTooltip('تكبير خريطة القلعة'));
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), closeTo(1.25, .001));
    await tester.tap(find.byTooltip('تصغير خريطة القلعة'));
    await tester.pumpAndSettle();
    expect(camera.value.getMaxScaleOnAxis(), closeTo(1, .001));
  });
}
