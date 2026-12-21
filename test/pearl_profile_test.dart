// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/pearl_profile_details.dart';
import 'package:roqksa/widgets/profile_identity.dart';

void main() {
  testWidgets(
    'pearl profile has a circular avatar and accessible tabs on a narrow phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    ProfileIdentity(
                      design: 6,
                      name: 'نواف',
                      id: '70318',
                      royalCover: true,
                    ),
                    PearlProfileDetails(
                      level: 36,
                      about: Text('نبذة العضو'),
                      posts: Text('منشورات العضو'),
                      relationship: Text('صديق'),
                      achievements: SizedBox.shrink(),
                      gifts: Text('الهدايا'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      final ring = find.byKey(const ValueKey('pearl-profile-avatar'));
      expect(tester.widget(ring), isA<ClipOval>());
      expect(tester.getSize(ring), const Size.square(112));
      expect(find.text('نواف'), findsOneWidget);
      expect(find.text('36'), findsOneWidget);
      expect(find.text('نبذة العضو'), findsOneWidget);
      await tester.tap(find.text('المنشورات'));
      await tester.pumpAndSettle();
      expect(find.text('منشورات العضو'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
