// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/member_name.dart';

void main() {
  testWidgets('name presets and custom colors render a moving shader', (tester) async {
    for (final appearance in [...animatedNameLabels.keys, 'motion:FF8732']) {
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: MemberName('روق', appearance: appearance),
        ),
      ));
      final before = tester.widget<ShaderMask>(find.byType(ShaderMask));
      await tester.pump(const Duration(milliseconds: 600));
      final after = tester.widget<ShaderMask>(find.byType(ShaderMask));

      expect(after.shaderCallback, isNot(same(before.shaderCallback)));
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion keeps the name gradient static', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Center(child: MemberName('روق', appearance: 'flame-motion')),
      ),
    ));
    final before = tester.widget<ShaderMask>(find.byType(ShaderMask));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<ShaderMask>(find.byType(ShaderMask)), same(before));
    expect(tester.takeException(), isNull);
  });
}
