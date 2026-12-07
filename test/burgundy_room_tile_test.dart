// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/burgundy_room_tile.dart';

void main() {
  testWidgets('featured burgundy card is readable and opens at phone width', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SizedBox(
              width: 320,
              child: BurgundyRoomTile(
                room: const {},
                title: 'اسم غرفة خاص طويل للاختبار على شاشة الجوال',
                featured: true,
                onOpen: () => opened = true,
              ),
            ),
          ),
        ),
      ),
    );

    final action = find.text('دخول الغرفة');
    expect(action, findsOneWidget);
    await tester.tap(action);
    expect(opened, isTrue);
    expect(tester.takeException(), isNull);
  });
}
