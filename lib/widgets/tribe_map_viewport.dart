import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

const tribeMapMaxScale = 3.0;

Matrix4 tribeMapTransform({
  required Offset worldPoint,
  required Offset screenPoint,
  required double scale,
}) => Matrix4.diagonal3Values(scale, scale, scale)
  ..setTranslationRaw(
    screenPoint.dx - worldPoint.dx * scale,
    screenPoint.dy - worldPoint.dy * scale,
    0,
  );

// Keep the main viewport inside a larger area so even at minimum zoom
// there is more than a screen available to explore along each axis.
double tribeMapMinimumScale(Size viewport, double sceneSize) =>
    2.2 * viewport.longestSide / sceneSize;

double tribeMapExplorationScale(Size viewport, double sceneSize) =>
    3.2 * viewport.longestSide / sceneSize;

Matrix4 tribeMapCamera({
  required Size viewport,
  required double sceneSize,
  required Offset worldPoint,
  required Offset screenPoint,
  required double scale,
}) {
  final minimum = tribeMapMinimumScale(viewport, sceneSize);
  final zoom = scale
      .clamp(minimum, math.max(minimum * 2, tribeMapMaxScale))
      .toDouble();
  final extent = sceneSize * zoom;
  return Matrix4.diagonal3Values(zoom, zoom, zoom)..setTranslationRaw(
    (screenPoint.dx - worldPoint.dx * zoom).clamp(
      math.min(0.0, viewport.width - extent),
      0.0,
    ),
    (screenPoint.dy - worldPoint.dy * zoom).clamp(
      math.min(0.0, viewport.height - extent),
      0.0,
    ),
    0,
  );
}

/// The viewport and terrain share one world-to-screen matrix. Map gestures
/// cover the viewport while the surrounding controls stay fixed.
class TribeMapViewport extends StatefulWidget {
  const TribeMapViewport({
    super.key,
    required this.transform,
    required this.sceneSize,
    this.onInteraction,
    required this.child,
  });

  final TransformationController transform;
  final double sceneSize;
  final VoidCallback? onInteraction;
  final Widget child;

  @override
  State<TribeMapViewport> createState() => _TribeMapViewportState();
}

class _TribeMapViewportState extends State<TribeMapViewport> {
  Offset _previousFocalPoint = Offset.zero;
  double _previousScale = 1;
  int _pointerCount = 0;

  void _start(ScaleStartDetails details) {
    _previousFocalPoint = details.localFocalPoint;
    _previousScale = 1;
    _pointerCount = details.pointerCount;
  }

  void _update(ScaleUpdateDetails details, Size viewport) {
    // Rebase when a finger joins or leaves so the map stays under the touch.
    if (details.pointerCount == _pointerCount && details.scale > 0) {
      final controller = widget.transform;
      final matrix = controller.value;
      final scale = matrix.getMaxScaleOnAxis() * details.scale / _previousScale;
      final next = tribeMapCamera(
        viewport: viewport,
        sceneSize: widget.sceneSize,
        worldPoint: controller.toScene(_previousFocalPoint),
        screenPoint: details.localFocalPoint,
        scale: scale,
      );
      widget.onInteraction?.call();
      controller.value = next;
    }
    _previousFocalPoint = details.localFocalPoint;
    _previousScale = math.max(details.scale, .001);
    _pointerCount = details.pointerCount;
  }

  void _scroll(PointerSignalEvent event, Size viewport) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final controller = widget.transform;
      final matrix = controller.value;
      final scale =
          matrix.getMaxScaleOnAxis() * math.exp(-event.scrollDelta.dy / 200);
      final next = tribeMapCamera(
        viewport: viewport,
        sceneSize: widget.sceneSize,
        worldPoint: controller.toScene(event.localPosition),
        screenPoint: event.localPosition,
        scale: scale,
      );
      widget.onInteraction?.call();
      controller.value = next;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => Listener(
      onPointerSignal: (event) => _scroll(event, bounds.biggest),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: _start,
        onScaleUpdate: (details) => _update(details, bounds.biggest),
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: widget.sceneSize,
            maxWidth: widget.sceneSize,
            minHeight: widget.sceneSize,
            maxHeight: widget.sceneSize,
            child: ValueListenableBuilder<Matrix4>(
              valueListenable: widget.transform,
              child: widget.child,
              builder: (_, matrix, child) =>
                  Transform(transform: matrix, child: child),
            ),
          ),
        ),
      ),
    ),
  );
}
