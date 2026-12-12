// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/room_gift_sheet.dart';

void main() {
  testWidgets('Gift sheet fits a narrow phone and sends to the chosen member', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const member = (uid: 'recipient', name: 'سارة', photoUrl: null);
    (int, int, String)? sent;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: .65,
              child: RoomGiftSheet(
                recipients: const [member],
                initialRecipient: null,
                senderUid: null,
                prices: Stream.value(const {1: 19}),
                soundEnabled: true,
                onToggleSound: () => false,
                onSendSymbol: (symbol, recipientUid) {},
                onSendGift: (gift, price, recipient) async {
                  sent = (gift.id, price, recipient.uid);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('باقة الورد'));
    await tester.pumpAndSettle();
    expect(find.text('اختر عضوًا'), findsOneWidget);

    await tester.tap(find.text('سارة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إرسال'));
    await tester.pumpAndSettle();
    expect(sent, (1, 19, 'recipient'));

    final symbolic = find.text('الرمزية');
    await tester.ensureVisible(symbolic);
    await tester.pumpAndSettle();
    await tester.tap(symbolic);
    await tester.pumpAndSettle();
    expect(find.text('مجانية'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
