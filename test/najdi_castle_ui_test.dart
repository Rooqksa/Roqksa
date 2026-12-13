// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_city_service.dart';
import 'package:roqksa/widgets/castle_detail_card.dart';
import 'package:roqksa/widgets/najdi_castle_ui.dart';

void main() {
  testWidgets('Najdi castle HUD shows resources, level and details on mobile', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final city = TribeCity.fromData({
      'levels': {'hall': 30},
      'units': {'infantry': 1280},
      'stock': {'wood': 2150000, 'stone': 1710000, 'food': 2230000},
    });
    var enteredCastle = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              CastleResourceBar(city: city),
              const SizedBox(
                width: 94,
                child: Column(
                  children: [CastleNameplate(name: 'نجد', level: 30)],
                ),
              ),
              CastleDetailCard(
                name: 'نجد',
                artwork: 'assets/tribes/world-castle-najdi-selection.webp',
                level: 30,
                primaryLabel: 'دخول القلعة',
                onPrimary: () => enteredCastle = true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final amount in ['2.15M', '1.71M', '2.23M', '1,280']) {
      expect(find.text(amount), findsOneWidget);
    }
    final nameplate = find.byType(CastleNameplate);
    expect(tester.getSize(nameplate).width, 94);
    expect(
      tester.getCenter(find.text('30')).dx,
      lessThan(
        tester
            .getCenter(
              find.descendant(of: nameplate, matching: find.text('نجد')),
            )
            .dx,
      ),
    );
    expect(find.text('المستوى 30'), findsOneWidget);
    await tester.tap(find.text('دخول القلعة'));
    expect(enteredCastle, isTrue);
    expect(tester.takeException(), isNull);
  });
}
