// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/premium_id_store.dart';
import 'package:roqksa/widgets/premium_id_catalog.dart';
import 'package:roqksa/widgets/premium_id_color.dart';

void main() {
  test(
    'premium ID colors include the reference gradient, gold and custom hex',
    () {
      expect(premiumIdPalette.length, 20);
      expect(premiumIdColors('ember'), contains(const Color(0xFFFFC32F)));
      expect(premiumIdColors('gold'), contains(const Color(0xFFFFFBCC)));
      expect(
        premiumIdColors('#aa9955'),
        List.filled(2, const Color(0xFFAA9955)),
      );
      expect(premiumIdColors('old-style'), premiumIdColors('ember'));
    },
  );

  testWidgets(
    'a colored premium ID fits a small profile and honors reduced motion',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: SizedBox(
                width: 120,
                child: PremiumIdBadge(
                  alias: (displayId: 'همس1234567890', style: 'gold'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('همس1234567890'), findsOneWidget);
      expect(find.byTooltip('نسخ الآيدي المميز'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('a premium ID replaces the regular ID until it is revoked', (
    tester,
  ) async {
    final changes = StreamController<PremiumIdAlias?>(sync: true);
    addTearDown(changes.close);
    const numericId = 'ID 12345678';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PremiumIdLabel(
            uid: 'member',
            aliasStream: changes.stream,
            fallback: const Text(numericId),
          ),
        ),
      ),
    );
    expect(find.text(numericId), findsNothing);

    changes.add(null);
    await tester.pumpAndSettle();
    expect(find.text(numericId), findsOneWidget);

    changes.add((displayId: 'لقب', style: 'ember'));
    await tester.pumpAndSettle();
    expect(find.text('لقب'), findsOneWidget);
    expect(find.text(numericId), findsNothing);

    changes.add(null);
    await tester.pumpAndSettle();
    expect(find.text(numericId), findsOneWidget);
    expect(find.text('لقب'), findsNothing);
  });
}
