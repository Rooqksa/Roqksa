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

  late final Paint _terrain = Paint()
    ..shader = ui.ImageShader(
      image,
      TileMode.repeated,
      TileMode.clamp,
      Matrix4.diagonal3Values(
        sceneSize / image.width,
        sceneSize / image.height,
        1,
      ).storage,
    )
    ..filterQuality = FilterQuality.medium;
  final Paint _imagePaint = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    final viewport = Offset.zero & size;
    final matrix = transform.value;
    final visible = MatrixUtils.transformRect(
      Matrix4.inverted(matrix),
      viewport,
    );
    final width = sceneSize * .085;
    final firstRow = (visible.top / sceneSize).floor();
    final lastRow = (visible.bottom / sceneSize).floor();

    canvas.save();
    canvas.clipRect(viewport);
    canvas.transform(matrix.storage);
    for (var row = firstRow; row <= lastRow; row++) {
      _paintTerrainStrip(canvas, visible, row * sceneSize, 0, sceneSize);
    }

    final firstSeam = ((visible.top - width) / sceneSize).ceil();
    final lastSeam = ((visible.bottom + width) / sceneSize).floor();
    for (var seam = firstSeam; seam <= lastSeam; seam++) {
      final top = seam * sceneSize - width;
      final band = Rect.fromLTRB(
        visible.left,
        top,
        visible.right,
        top + width * 2,
      );
      _paintTerrainStrip(
        canvas,
        visible,
        top,
        sceneSize - width,
        width,
        stretch: 2,
      );
      canvas.saveLayer(band.intersect(visible), Paint());
      _paintTerrainStrip(canvas, visible, top, 0, width, stretch: 2);
      _fadeEdge(canvas, band, Alignment.topCenter, Alignment.bottomCenter);
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintTerrainStrip(
    Canvas canvas,
    Rect visible,
    double top,
    double sourceTop,
    double height, {
    double stretch = 1,
  }) {
    final terrain = Rect.fromLTRB(
      visible.left,
      sourceTop,
      visible.right,
      sourceTop + height,
    );
    final width = sceneSize * .085;
    final firstSeam = ((visible.left - width) / sceneSize).ceil();
    final lastSeam = ((visible.right + width) / sceneSize).floor();

    canvas.save();
    canvas.translate(0, top);
    canvas.scale(1, stretch);
    canvas.translate(0, -sourceTop);
    canvas.clipRect(terrain);
    canvas.drawRect(terrain, _terrain);
    for (var seam = firstSeam; seam <= lastSeam; seam++) {
      _blendTerrainEdges(canvas, width, seam * sceneSize);
    }
    canvas.restore();
  }

  void _blendTerrainEdges(Canvas canvas, double width, double seam) {
    final band = Rect.fromLTWH(seam - width, 0, width * 2, sceneSize);
    final sourceWidth = image.width * width / sceneSize;
    final height = image.height.toDouble();
    final east = Rect.fromLTWH(
      image.width - sourceWidth,
      0,
      sourceWidth,
      height,
    );
    final west = Rect.fromLTWH(0, 0, sourceWidth, height);

    // Both sections face the original direction. Blend only their adjoining edges.
    canvas.drawImageRect(image, east, band, _imagePaint);
    canvas.saveLayer(band, Paint());
    canvas.drawImageRect(image, west, band, _imagePaint);
    _fadeEdge(canvas, band, Alignment.centerLeft, Alignment.centerRight);
    canvas.restore();
  }

  void _fadeEdge(Canvas canvas, Rect band, Alignment start, Alignment end) {
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: start,
          end: end,
          colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(TribeWorldTerrainPainter oldDelegate) =>
      transform != oldDelegate.transform ||
      sceneSize != oldDelegate.sceneSize ||
      image != oldDelegate.image;
}
