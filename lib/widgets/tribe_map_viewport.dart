import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

const tribeMapMinScale = .32;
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

/// Fits every edge of the terrain inside the visible part of the map.
Matrix4 tribeMapOverview({
  required Size viewport,
  required double sceneSize,
  double topOverlay = 118,
}) {
  final clear = Rect.fromLTRB(
    math.min(96, viewport.width * .24),
    math.min(topOverlay, viewport.height * .24),
    viewport.width - math.min(15, viewport.width * .05),
    viewport.height - math.min(62, viewport.height * .15),
  );
  return tribeMapTransform(
    worldPoint: Offset(sceneSize / 2, sceneSize / 2),
    screenPoint: clear.center,
    scale: math.min(
      tribeMapMaxScale,
      math.min(clear.width, clear.height) / sceneSize,
    ),
  );
}

/// Leave enough terrain on screen to recover from a long drag at any zoom.
Matrix4 tribeMapKeepVisible(Matrix4 matrix, Size viewport, double sceneSize) {
  final extent = sceneSize * matrix.getMaxScaleOnAxis();
  final visibleX = math.min(extent, viewport.width) * .45;
  final visibleY = math.min(extent, viewport.height) * .45;
  return matrix..setTranslationRaw(
    matrix.entry(0, 3).clamp(visibleX - extent, viewport.width - visibleX),
    matrix.entry(1, 3).clamp(visibleY - extent, viewport.height - visibleY),
    0,
  );
}

/// The viewport and terrain share one world-to-screen matrix. Only the
/// transformed scene participates in map gestures, leaving the HUD fixed.
class TribeMapViewport extends StatefulWidget {
  const TribeMapViewport({
    super.key,
    required this.transform,
    required this.sceneSize,
    this.minScale = tribeMapMinScale,
    this.onInteraction,
    required this.child,
  });

  final TransformationController transform;
  final double sceneSize;
  final double minScale;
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
      final next = tribeMapTransform(
        worldPoint: controller.toScene(_previousFocalPoint),
        screenPoint: details.localFocalPoint,
        scale: scale.clamp(widget.minScale, tribeMapMaxScale),
      );
      widget.onInteraction?.call();
      controller.value = tribeMapKeepVisible(next, viewport, widget.sceneSize);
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
      final next = tribeMapTransform(
        worldPoint: controller.toScene(event.localPosition),
        screenPoint: event.localPosition,
        scale: scale.clamp(widget.minScale, tribeMapMaxScale),
      );
      widget.onInteraction?.call();
      controller.value = tribeMapKeepVisible(next, viewport, widget.sceneSize);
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
