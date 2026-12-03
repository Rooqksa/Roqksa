// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/screens/bubbles_screen.dart';
import 'package:roqksa/screens/features_screen.dart';
import 'package:roqksa/screens/game_screen.dart';
import 'package:roqksa/widgets/styled_room_card.dart';

void main() {
  testWidgets('burgundy cards use live room names and open the selected room',
      (tester) async {
    final style = ValueNotifier(RoomStyle.burgundy);
    addTearDown(style.dispose);
    var opened = false;
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: ListView(
            children: [
              StyledRoomCard(
                style: style,
                palette: 0,
                room: const {'active': true},
                listeners: 3,
                support: null,
                title: 'مجلس الأصدقاء',
                onOpen: () => opened = true,
              ),
            ],
          ),
        ),
      ),
    ));
    expect(find.text('مجلس الأصدقاء'), findsOneWidget);
    expect(find.text('3 مستمع'), findsOneWidget);
    await tester.tap(find.text('انضمام'));
    expect(opened, isTrue);
  });

  testWidgets('illustrated game cards open Carrom and the local Bubbles game',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: FeaturesScreen())));
    expect(tester.takeException(), isNull, reason: 'before Carrom tap');
    await tester.tap(find.text('كيرم'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'before Carrom ready');
    expect(tester.widget<GameScreen>(find.byType(GameScreen)).gameIndex, 0);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('فقاعات'));
    expect(tester.takeException(), isNull, reason: 'before Bubbles tap');
    await tester.tap(find.text('فقاعات'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'before Bubbles ready');
    expect(find.byType(BubblesScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('إطلاق نحو العمود 1'));
    await tester.pump();
    await tester.tap(find.text('إعادة اللعبة'));
    await tester.pump();
    expect(find.text('النقاط: 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
