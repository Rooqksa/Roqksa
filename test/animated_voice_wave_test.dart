// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/voice_wave_catalog.dart';
import 'package:roqksa/widgets/voice_wave_art.dart';

void main() {
  testWidgets('all 55 waves paint as static store thumbnails', (tester) async {
    final ids = VoiceWaveCollection.animatedIds;
    expect(ids.length, 55);
    expect(ids.take(5).map((id) => VoiceWaveCollection.selectedDesigns[id]), [
      7,
      20,
      26,
      27,
      30,
    ]);
    expect(ids.skip(5).first, 201);
    expect(ids.last, 250);
    expect(const VoiceWaveListing().priceLabel, 'غير مسعّرة');
    expect(
      const VoiceWaveListing(
        prices: {
          VoiceWaveTerm.daily: 0,
          VoiceWaveTerm.weekly: 100,
          VoiceWaveTerm.monthly: 300,
        },
      ).priceLabel,
      'تتوفر مدة مجانية',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: Wrap(
            children: [for (final id in ids) VoiceWaveArt(id: id, size: 22)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('new wave starts preview animation and can return to idle', (
    tester,
  ) async {
    Widget preview(bool animate) => MaterialApp(
      home: Center(child: VoiceWaveArt(id: 250, size: 85, animate: animate)),
    );

    await tester.pumpWidget(preview(true));
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(preview(false));
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });
}
