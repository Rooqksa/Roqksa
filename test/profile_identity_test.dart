// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/profile_identity.dart';

void main() {
  testWidgets('official profile shows real level and VIP at phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> showIdentity({int? level, int? vip}) => tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: ProfileIdentity(
                design: 6,
                name: 'عضو اسم حسابه طويل',
                id: '80265980',
                role: 'مالك الروم',
                level: level,
                vip: vip,
              ),
            ),
          ),
        ),
      ),
    );

    await showIdentity(level: 24, vip: 7);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('VIP 7'), findsOneWidget);
    expect(find.text('مستوى الحساب'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await showIdentity();
    expect(find.text('24'), findsNothing);
    expect(find.text('VIP 7'), findsNothing);
    expect(find.text('VIP —'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
