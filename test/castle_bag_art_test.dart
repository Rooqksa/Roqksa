// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/castle_bag_service.dart';
import 'package:roqksa/widgets/castle_bag_art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every default castle bag item has one illustration', () async {
    final raw = await rootBundle.loadString(
      'assets/tribes/castle-bag-catalog.json',
    );
    final ids = (jsonDecode(raw) as List).map((item) => item['id']);
    final mapped = [...CastleBagArt.resources, ...CastleBagArt.equipment];
    expect(mapped, unorderedEquals(ids));
  });

  testWidgets('custom items keep the artwork of their effect', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 60,
            child: CastleBagArt(
              item: CastleBagItem({
                'id': 'custom-wood',
                'template': 'wood_10k',
                'icon': '🪵',
              }),
            ),
          ),
        ),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as AssetImage).assetName,
      'assets/tribes/castle-bag-resources.webp',
    );
    expect(
      tester
          .widget<Align>(
            find.descendant(
              of: find.byType(CastleBagArt),
              matching: find.byType(Align),
            ),
          )
          .alignment,
      Alignment.topLeft,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
