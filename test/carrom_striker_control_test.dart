// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/carrom_striker_control.dart';

void main() {
  testWidgets('a downward pull from the striker shoots without scrolling', (
    tester,
  ) async {
    final scroll = ScrollController();
    final shots = <Offset>[];
    Offset? aim;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 120),
              Center(
                child: SizedBox.square(
                  dimension: 58,
                  child: CarromStrikerControl(
                    boardScale: 1,
                    onAim: (value) => aim = value,
                    onRelease: shots.add,
                  ),
                ),
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      ),
    );

    final start = tester.getCenter(find.byType(CarromStrikerControl));
    final gesture = await tester.startGesture(start + const Offset(15, 10));
    await gesture.moveBy(const Offset(12, 90));
    await tester.pump();
    expect(aim, const Offset(-12, -72));
    expect(scroll.offset, 0);
    await gesture.up();
    expect(shots, [const Offset(-12, -72)]);
    expect(aim, isNull);

    final cancelled = await tester.startGesture(start);
    await cancelled.moveBy(const Offset(0, 30));
    await cancelled.cancel();
    expect(shots, hasLength(1));
    expect(aim, isNull);

    await tester.tapAt(start);
    expect(shots, hasLength(1));

    await tester.dragFrom(start + const Offset(90, 0), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    await tester.pumpWidget(const SizedBox.shrink());
    scroll.dispose();
  });
}
