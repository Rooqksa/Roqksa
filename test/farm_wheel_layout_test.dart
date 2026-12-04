// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/screens/farm_wheel_screen.dart';

void main() {
  testWidgets('mobile wheel keeps all five amounts and results on screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: FarmWheelScreen()));
    await tester.pumpAndSettle();

    final amounts = [10, 500, 6000, 30000, 100000];
    final row = tester.getCenter(find.text('10')).dy;
    for (final amount in amounts) {
      final label = find.text('$amount');
      expect(label, findsOneWidget);
      expect(tester.getCenter(label).dy, closeTo(row, .5));
    }
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == 'الأسد',
      ),
      findsOneWidget,
    );
    expect(
      tester.getBottomLeft(find.text('تأكيد الاختيارات')).dy,
      lessThan(660),
    );
    expect(tester.getBottomLeft(find.text('آخر النتائج')).dy, lessThan(660));
    expect(tester.takeException(), isNull);
  });
}
