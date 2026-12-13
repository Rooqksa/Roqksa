// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/profile_tribe_banner.dart';

void main() {
  testWidgets('a long tribe name fits beside the grant action on mobile', (
    tester,
  ) async {
    const name = 'قبيلة طويلة الاسم لاختبار العرض في الصفحة الشخصية';
    var opened = false;
    var granted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 300,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: ProfileTribeBanner(
                name: name,
                trailing: OutlinedButton(
                  onPressed: () => granted = true,
                  child: const Text('وهب شارة'),
                ),
                onTap: () => opened = true,
              ),
            ),
          ),
        ),
      ),
    );

    final badge = find.text(name);
    final grant = find.text('وهب شارة');
    expect(tester.getCenter(badge).dx, greaterThan(tester.getCenter(grant).dx));
    await tester.tap(badge);
    await tester.tap(grant);
    expect(tester.takeException(), isNull);
    expect(opened, isTrue);
    expect(granted, isTrue);
  });
}
