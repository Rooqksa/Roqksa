// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/profile_identity.dart';
import 'package:roqksa/widgets/royal_public_profile.dart';

void main() {
  testWidgets('royal cover, member data and actions fit a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var sentGift = false;
    var openedChat = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(10),
              children: [
                const ProfileIdentity(
                  design: 6,
                  royalCover: true,
                  name: 'اسم طويل لاختبار الملف الشخصي على الجوال',
                  id: '47180324',
                  level: 24,
                  vip: 10,
                  room: Chip(label: Text('باريس نجد')),
                  tribe: Chip(label: Text('قبيلة همس الخليج')),
                ),
                const RoyalProfileTabs(
                  about: Text('نبذة العضو'),
                  posts: Text('لا توجد منشورات متاحة للعرض.'),
                ),
              ],
            ),
            bottomNavigationBar: RoyalProfileActions(
              onGift: () => sentGift = true,
              contact: OutlinedButton(
                onPressed: () => openedChat = true,
                child: const Text('محادثة'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('royal-profile-header')), findsOneWidget);
    expect(find.text('ID 47180324'), findsOneWidget);
    expect(find.text('VIP 10'), findsOneWidget);
    expect(find.text('نبذة العضو'), findsOneWidget);
    await tester.ensureVisible(find.text('المنشورات'));
    await tester.tap(find.text('المنشورات'));
    await tester.pumpAndSettle();
    expect(find.text('لا توجد منشورات متاحة للعرض.'), findsOneWidget);
    expect(find.text('نبذة العضو'), findsNothing);
    await tester.tap(find.text('محادثة'));
    await tester.tap(find.text('إرسال هدية'));
    expect(openedChat, isTrue);
    expect(sentGift, isTrue);
    expect(tester.takeException(), isNull);
  });
}
