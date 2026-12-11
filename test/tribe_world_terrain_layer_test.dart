import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/tribe_map_viewport.dart';
import 'package:roqksa/widgets/tribe_world_terrain_layer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'terrain continues in all four directions in the original orientation',
    () async {
      final asset = await rootBundle.load(
        TribeWorldTerrainLayer.asset.assetName,
      );
      final codec = await ui.instantiateImageCodec(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
      );
      addTearDown(codec.dispose);
      final texture = (await codec.getNextFrame()).image;
      addTearDown(texture.dispose);
      final controller = TransformationController();
      addTearDown(controller.dispose);

      const extent = 256.0;
      final painter = TribeWorldTerrainPainter(controller, extent, texture);
      Future<List<int>> sample(Offset point) async {
        controller.value = tribeMapTransform(
          worldPoint: point,
          screenPoint: Offset.zero,
          scale: 1,
        );
        final recorder = ui.PictureRecorder();
        painter.paint(Canvas(recorder), const Size(1, 1));
        final picture = recorder.endRecording();
        final pixel = await picture.toImage(1, 1);
        try {
          final rgba = (await pixel.toByteData())!;
          return rgba.buffer.asUint8List(
            rgba.offsetInBytes,
            rgba.lengthInBytes,
          );
        } finally {
          pixel.dispose();
          picture.dispose();
        }
      }

      const sea = Offset(230, 196);
      const land = Offset(48, 160);
      final seaColor = await sample(sea);
      final landColor = await sample(land);
      expect(seaColor[2], greaterThan(seaColor[0]));
      expect(landColor[0], greaterThan(landColor[2]));
      expect(seaColor.last, 255);
      expect(landColor.last, 255);

      for (final horizontal in [-extent * 9, -extent, extent, extent * 9]) {
        expect(await sample(sea.translate(horizontal, 0)), seaColor);
        expect(await sample(land.translate(horizontal, 0)), landColor);
        expect((await sample(Offset(horizontal - 1, 160))).last, 255);
        expect((await sample(Offset(horizontal, 160))).last, 255);
        expect((await sample(Offset(horizontal + 1, 160))).last, 255);
      }
      for (final vertical in [-extent * 9, -extent, extent, extent * 9]) {
        expect(await sample(sea.translate(0, vertical)), seaColor);
        expect(await sample(land.translate(0, vertical)), landColor);
        expect((await sample(Offset(48, vertical - 1))).last, 255);
        expect((await sample(Offset(48, vertical))).last, 255);
        expect((await sample(Offset(extent, vertical))).last, 255);
      }
    },
  );
}
