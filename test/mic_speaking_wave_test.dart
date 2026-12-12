// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/mic_speaking_wave.dart';

void main() {
  testWidgets('speech wave fades in and remains mounted until fade-out ends', (
    tester,
  ) async {
    final speaking = ValueNotifier(false);
    addTearDown(speaking.dispose);
    const wave = Key('wave');

    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: speaking,
          builder: (context, active, child) =>
              MicSpeakingWave(speaking: active, child: child!),
          child: const SizedBox.square(key: wave, dimension: 90),
        ),
      ),
    );

    expect(find.byKey(wave), findsNothing);
    speaking.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final opacity = find.ancestor(
      of: find.byKey(wave),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(opacity).opacity, closeTo(.5, .01));
    await tester.pump(const Duration(milliseconds: 125));
    expect(tester.widget<Opacity>(opacity).opacity, 1);

    speaking.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(tester.widget<Opacity>(opacity).opacity, closeTo(.5, .01));
    await tester.pump(const Duration(milliseconds: 125));
    expect(find.byKey(wave), findsNothing);
  });
}
