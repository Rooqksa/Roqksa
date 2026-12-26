// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/vip_kit/vip_kit_collection.dart';
import 'package:roqksa/widgets/royal_vip_room_entry.dart';

void main() {
  testWidgets('entry banner leaves room controls tappable and ends once', (tester) async {
    var tapped = 0;
    var finished = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Center(child: TextButton(onPressed: () => tapped++, child: const Text('Mic'))),
            RoyalVipRoomEntry(
              arrival: const RoyalVipArrival(
                id: 'test',
                memberName: 'روق',
                collection: VipKitCollection.gold,
                allowRemote: false,
              ),
              sound: false,
              onFinished: () => finished++,
            ),
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('دخل روق الغرفة'), findsOneWidget);
    await tester.tap(find.text('Mic'));
    expect(tapped, 1);
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('دخل روق الغرفة'), findsNothing);
    expect(finished, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(finished, 1);
  });
}
