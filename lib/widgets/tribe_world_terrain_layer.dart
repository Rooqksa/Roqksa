import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

class TribeWorldTerrainLayer extends StatefulWidget {
  const TribeWorldTerrainLayer({
    super.key,
    required this.transform,
    required this.sceneSize,
  });

  static const asset = AssetImage('assets/tribes/world-terrain-natural.webp');

  final TransformationController transform;
  final double sceneSize;

  @override
  State<TribeWorldTerrainLayer> createState() => _TribeWorldTerrainLayerState();
}

class _TribeWorldTerrainLayerState extends State<TribeWorldTerrainLayer> {
  ImageStream? _stream;
  ImageInfo? _image;
  late final _listener = ImageStreamListener(_onImage);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = TribeWorldTerrainLayer.asset.resolve(
      createLocalImageConfiguration(context),
    );
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  void _onImage(ImageInfo image, bool synchronousCall) {
    final previous = _image;
    setState(() => _image = image);
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image?.image;
    return IgnorePointer(
      child: ColoredBox(
        color: const Color(0xFF243F42),
        child: image == null
            ? const SizedBox.expand()
            : CustomPaint(
                painter: TribeWorldTerrainPainter(
                  widget.transform,
                  widget.sceneSize,
                  image,
                ),
              ),
      ),
    );
  }
}

class TribeWorldTerrainPainter extends CustomPainter {
  TribeWorldTerrainPainter(this.transform, this.sceneSize, this.image)
    : super(repaint: transform);

  final TransformationController transform;
  final double sceneSize;
  final ui.Image image;

  // Reflect adjoining tiles so rivers, coastlines and land meet at each edge.
  // The first tile stays aligned with the castle and path coordinates.
  late final Paint _terrain = Paint()
    ..shader = ui.ImageShader(
      image,
      TileMode.mirror,
      TileMode.mirror,
      Matrix4.diagonal3Values(
        sceneSize / image.width,
        sceneSize / image.height,
        1,
      ).storage,
    )
    ..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.transform(transform.value.storage);
    canvas.drawPaint(_terrain);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TribeWorldTerrainPainter oldDelegate) =>
      transform != oldDelegate.transform ||
      sceneSize != oldDelegate.sceneSize ||
      image != oldDelegate.image;
}
