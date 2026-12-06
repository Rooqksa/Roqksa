// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/vip_color.dart';

void main() {
  testWidgets('all 17 ranks have one readable badge and a distinct emblem', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 280,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var level = 1; level <= 17; level++)
                VipRankBadge(
                  level: level,
                  color: level.isEven ? Colors.black : Colors.white,
                ),
            ],
          ),
        ),
      ),
    ));

    for (var level = 1; level <= 17; level++) {
      expect(find.text('VIP $level'), findsOneWidget);
    }
    final emblems = tester.widgetList<Icon>(find.byType(Icon))
        .map((widget) => widget.icon).toSet();
    expect(emblems, hasLength(17));
    expect(tester.takeException(), isNull);
  });
}
