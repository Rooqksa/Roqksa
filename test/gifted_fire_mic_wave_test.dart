// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/gifted_fire_mic_wave.dart';
import 'package:roqksa/widgets/mic_speaking_wave.dart';

void main() {
  testWidgets('custom microphone wave appears only while speaking', (
    tester,
  ) async {
    Widget seat(bool speaking) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(
          body: Center(
            child: MicSpeakingWave(
              speaking: speaking,
              child: const GiftedFireMicWave(label: 'همس الخليج', size: 90),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(seat(false));
    expect(find.byType(GiftedFireMicWave), findsNothing);

    await tester.pumpWidget(seat(true));
    final wave = tester.widget<GiftedFireMicWave>(
      find.byType(GiftedFireMicWave),
    );
    expect(wave.label, 'همس الخليج');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(seat(false));
    expect(find.byType(GiftedFireMicWave), findsNothing);
  });
}
