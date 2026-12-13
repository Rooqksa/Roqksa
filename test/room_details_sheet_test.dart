// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_service.dart';
import 'package:roqksa/widgets/room_details_sheet.dart';

void main() {
  testWidgets('the room overview exposes member, tribe and follow actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final following = Stream.value(false);
    String? openedTribe;
    var openedMembers = false;
    bool? followed;
    await tester.pumpWidget(
      MaterialApp(
        home: RoomDetailsSheet(
          title: 'باريس نجد',
          number: '51590790',
          level: 12,
          thumbnail: const SizedBox.square(dimension: 58),
          tribe: Tribe.fromJson({
            'id': 'tribe',
            'name': 'قبيلة روق',
            'description': '',
            'leaderUid': 'leader',
            'level': 4,
            'memberUids': <String>[],
          }),
          memberCount: 5,
          members: const [Text('عضو')],
          following: following,
          onFollow: (value) async => followed = value,
          onMembers: () => openedMembers = true,
          onTribe: (id) => openedTribe = id,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('قبيلة روق'));
    await tester.tap(find.text('عرض الأعضاء'));
    await tester.ensureVisible(find.text('متابعة'));
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(openedTribe, 'tribe');
    expect(openedMembers, isTrue);
    expect(followed, isTrue);
  });
}
