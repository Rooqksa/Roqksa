// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/screens/voice_wave_details_screen.dart';
import 'package:roqksa/services/voice_wave_catalog.dart';

void main() {
  testWidgets('an unpriced wave can start and stop the preview', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: VoiceWaveDetailsScreen(uid: 'member', id: 2, listing: VoiceWaveListing()),
      ),
    );

    expect(find.text('موجة 2'), findsOneWidget);
    expect(find.text('غير مسعّرة'), findsOneWidget);
    await tester.tap(find.text('معاينة'));
    await tester.pump();
    expect(find.text('إيقاف المعاينة'), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    await tester.tap(find.text('إيقاف المعاينة'));
    await tester.pumpAndSettle();
    expect(find.text('معاينة'), findsOneWidget);
  });
}
