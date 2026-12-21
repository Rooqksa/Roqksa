// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/screens/space_wheel_screen.dart';

void main() {
  testWidgets('spins at 13 seconds and clears the choice between rounds', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SpaceWheelScreen()));

    expect(find.text('تبدأ خلال 13 ث'), findsOneWidget);
    expect(find.textContaining('13 ث\n'), findsOneWidget);
    expect(find.text('نقاط اللعب المجانية: 100000'), findsOneWidget);
    final chick = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics && widget.properties.label == 'كتكوت، 40 أضعاف',
    );
    await tester.tap(chick.first);
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('تبدأ خلال 1 ث'), findsOneWidget);
    expect(find.text('نقاط اللعب المجانية: 100000'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('العجلة تدور…'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('space-wheel-active-glow')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('space-wheel-trail-glow')),
      findsOneWidget,
    );
    expect(find.text('نقاط اللعب المجانية: 99990'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1360));
    expect(find.text('تبدأ خلال 13 ث'), findsOneWidget);
    final history = find.byKey(const ValueKey('space-wheel-history-0'));
    expect(tester.widget<Text>(history).data, isNot('—'));
    final balance = find.textContaining('نقاط اللعب المجانية:');
    final afterResult = tester.widget<Text>(balance).data;

    await tester.pump(const Duration(seconds: 13));
    expect(find.text('العجلة تدور…'), findsOneWidget);
    expect(tester.widget<Text>(balance).data, afterResult);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('tapping adds once and holding adds until release', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SpaceWheelScreen()));
    final chick = find
        .byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'كتكوت، 40 أضعاف',
        )
        .first;

    await tester.tap(chick);
    await tester.tap(chick);
    await tester.pump();
    expect(tester.widget<Semantics>(chick).properties.value, '20');

    final hold = await tester.startGesture(tester.getCenter(chick));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(tester.widget<Semantics>(chick).properties.value, '50');
    await hold.up();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<Semantics>(chick).properties.value, '50');

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
