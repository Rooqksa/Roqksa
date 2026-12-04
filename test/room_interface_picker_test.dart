// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/styled_room_card.dart';

void main() {
  testWidgets('room style previews require confirmation on a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final style = ValueNotifier(RoomStyle.terrain);
    addTearDown(style.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Column(children: [RoomStylePicker(style: style)]),
          ),
        ),
      ),
    );

    Future<void> openStyleMenu() async {
      await tester.tap(find.text('تغيير الشكل'));
      await tester.pumpAndSettle();
    }

    Future<void> apply(RoomStyle option) async {
      final previous = style.value;
      await tester.tap(find.text(option.label));
      await tester.pumpAndSettle();
      expect(style.value, previous);
      await tester.ensureVisible(find.text('تطبيق'));
      await tester.tap(find.text('تطبيق'));
      await tester.pumpAndSettle();
      expect(style.value, option);
    }

    for (final option in [RoomStyle.wave, RoomStyle.castle]) {
      await openStyleMenu();
      expect(find.byType(StyledRoomCard), findsNWidgets(3));
      await tester.ensureVisible(find.text('تغيير الواجهة'));
      await tester.tap(find.text('تغيير الواجهة'));
      await tester.pumpAndSettle();
      expect(find.byType(StyledRoomCard), findsNWidgets(4));
      await apply(option);
    }

    await openStyleMenu();
    await tester.tap(find.text(RoomStyle.burgundy.label));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(style.value, RoomStyle.castle);

    await openStyleMenu();
    await apply(RoomStyle.film);
    expect(tester.takeException(), isNull);
  });
}
