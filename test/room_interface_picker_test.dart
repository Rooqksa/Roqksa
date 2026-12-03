// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/styled_room_card.dart';

void main() {
  testWidgets(
    'the room interface menu applies both designs and keeps the previous styles',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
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

      Finder menuItem(String label) => find.ancestor(
            of: find.text(label),
            matching:
                find.byWidgetPredicate((widget) => widget is PopupMenuItem),
          );

      for (final option in [RoomStyle.wave, RoomStyle.castle]) {
        await openStyleMenu();
        await tester.tap(menuItem('تغيير الواجهة'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(option.label));
        await tester.pumpAndSettle();
        expect(style.value, option);
      }

      await openStyleMenu();
      await tester.tap(menuItem(RoomStyle.film.label));
      await tester.pumpAndSettle();
      expect(style.value, RoomStyle.film);
    },
  );
}
