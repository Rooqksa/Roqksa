// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/royal_carrom_design.dart';

void main() {
  testWidgets('royal cards and mode buttons fit a narrow room screen', (
    tester,
  ) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 290,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const RoyalCarromTitle(),
                  RoyalCarromModes(
                    selected: 2,
                    onSelect: (count) => selected = count,
                  ),
                  const Row(
                    children: [
                      Expanded(
                        child: RoyalCarromPlayer(
                          number: 1,
                          name: 'اسم لاعب طويل جدًا على شاشة الجوال',
                          score: 10,
                          seconds: 20,
                          active: true,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: RoyalCarromPlayer(
                          number: 2,
                          name: 'سارة',
                          score: 2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('٤ لاعبين'));
    expect(selected, 4);
    expect(find.text('كيرم ملكي'), findsOneWidget);
    expect(find.text('٢٠'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
