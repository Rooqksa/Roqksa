// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/castle_store_pack.dart';

void main() {
  testWidgets('castle bundle is compact and can be previewed without payment', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topCenter,
                child: CastleStorePack(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final image = find.byType(Image);
    expect(tester.getSize(image).width, 68);
    final buy = find.widgetWithText(FilledButton, 'شراء بـ 250 ريال');
    expect(tester.widget<FilledButton>(buy).onPressed, isNull);
    expect(find.text('الدفع غير متاح حاليًا'), findsOneWidget);

    await tester.tap(find.text('عرض التفاصيل'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
