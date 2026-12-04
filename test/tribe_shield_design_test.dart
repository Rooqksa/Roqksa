// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_army_service.dart';
import 'package:roqksa/widgets/tribe_army_panel.dart';
import 'package:roqksa/widgets/tribe_shield_design.dart';

void main() {
  testWidgets(
    'shield design keeps castle and army controls on a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: tribeShieldTheme(ThemeData.dark()),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  const TribeShieldBanner(
                    name: 'قبيلة روق',
                    level: 'المستوى ٣',
                  ),
                  TribeArmyPanel(
                    tribeId: 'example',
                    isLeader: true,
                    tribeName: 'قبيلة روق',
                    canEnterCity: true,
                    snapshot: AsyncSnapshot.withData(
                      ConnectionState.active,
                      TribeArmySetup(castle: 2, soldiers: {5}),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('قبيلة روق'), findsOneWidget);
      expect(find.text('المستوى ٣'), findsOneWidget);
      expect(find.text('دخول القلعة'), findsOneWidget);
      expect(find.text('اختيار القلعة والجيش'), findsOneWidget);
      expect(find.text('حصن جبلي'), findsOneWidget);
      await tester.tap(find.text('تشكيلة الجيش'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('مقاتل صحراوي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
