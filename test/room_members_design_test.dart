// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_moderation_service.dart';
import 'package:roqksa/widgets/room_members_design.dart';

void main() {
  testWidgets('the burgundy roster keeps its tabs, search and row actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var opened = false;
    var closed = false;
    var query = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoomMembersSheet(
            onClose: () => closed = true,
            pages: [
              Column(
                children: [
                  RoomMemberSearch(onChanged: (value) => query = value),
                  RoomMemberDesignRow(
                    name: 'روق',
                    role: RoomRole.host,
                    onOpen: () => opened = true,
                  ),
                ],
              ),
              const Center(child: Text('ترتيب الزعماء')),
              const Center(child: Text('ترتيب النجوم')),
            ],
          ),
        ),
      ),
    );

    expect(find.text('مالك الروم'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'روق');
    expect(query, 'روق');
    await tester.tap(
      find.descendant(
        of: find.byType(RoomMemberDesignRow),
        matching: find.text('روق'),
      ),
    );
    expect(opened, isTrue);
    await tester.tap(find.text('الزعيم'));
    await tester.pumpAndSettle();
    expect(find.text('ترتيب الزعماء'), findsOneWidget);
    await tester.tap(find.text('النجم'));
    await tester.pumpAndSettle();
    expect(find.text('ترتيب النجوم'), findsOneWidget);
    await tester.tap(find.text('تم'));
    expect(closed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the room roster opens without the attendance ranking tabs', (
    tester,
  ) async {
    var settings = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoomMembersSheet(
            onClose: () {},
            title: 'الأعضاء',
            onRosterSettings: () => settings = true,
            pages: const [Center(child: Text('قائمة الأعضاء'))],
          ),
        ),
      ),
    );

    expect(find.text('الأعضاء'), findsOneWidget);
    expect(find.text('المتواجدون'), findsNothing);
    expect(find.text('الزعيم'), findsNothing);
    await tester.tap(find.byTooltip('خيارات الأعضاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إعدادات الغرفة'));
    await tester.pumpAndSettle();
    expect(settings, isTrue);
    expect(tester.takeException(), isNull);
  });
}
