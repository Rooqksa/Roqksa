import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

const tribeMapMinScale = .32;
const tribeMapMaxScale = 3.0;

double tribeMapAngle(Matrix4 matrix) =>
    math.atan2(matrix.entry(1, 0), matrix.entry(0, 0));

Matrix4 tribeMapTransform({
  required Offset worldPoint,
  required Offset screenPoint,
  required double scale,
  double angle = 0,
}) {
  final matrix = Matrix4.diagonal3Values(scale, scale, scale)..rotateZ(angle);
  final anchor = MatrixUtils.transformPoint(matrix, worldPoint);
  return matrix..setTranslationRaw(
    screenPoint.dx - anchor.dx,
    screenPoint.dy - anchor.dy,
    0,
  );
}

/// Frames the home marker and nearby cities in the clear part of the map.
Matrix4 tribeMapOverview({
  required Size viewport,
  required Offset home,
  required Iterable<Offset> neighbors,
  double topOverlay = 118,
}) {
  var scene = Rect.fromCenter(center: home, width: 1, height: 1);
  for (final neighbor in neighbors.take(3)) {
    scene = scene.expandToInclude(
      Rect.fromCenter(center: neighbor, width: 1, height: 1),
    );
  }
  // Include the artwork above each marker and its label below.
  scene = Rect.fromLTRB(
    scene.left - 61,
    scene.top - 95,
    scene.right + 61,
    scene.bottom + 34,
  );
  final clear = Rect.fromLTRB(
    math.min(100, viewport.width * .24),
    math.min(topOverlay, viewport.height * .24),
    viewport.width - math.min(18, viewport.width * .05),
    viewport.height - math.min(64, viewport.height * .15),
  );
  final scale = math
      .min(clear.width / scene.width, clear.height / scene.height)
      .clamp(tribeMapMinScale, 1.0);
  return tribeMapTransform(
    worldPoint: scene.center,
    screenPoint: clear.center,
    scale: scale,
  );
}

/// The viewport and terrain share one world-to-screen matrix. Only the
/// transformed scene participates in map gestures, leaving the HUD fixed.
class TribeMapViewport extends StatefulWidget {
  const TribeMapViewport({
    super.key,
    required this.transform,
    required this.sceneSize,
    required this.child,
  });

  final TransformationController transform;
  final double sceneSize;
  final Widget child;

  @override
  State<TribeMapViewport> createState() => _TribeMapViewportState();
}

class _TribeMapViewportState extends State<TribeMapViewport> {
  Offset _previousFocalPoint = Offset.zero;
  double _previousScale = 1;
  double _previousRotation = 0;
  int _pointerCount = 0;

  void _start(ScaleStartDetails details) {
    _previousFocalPoint = details.localFocalPoint;
    _previousScale = 1;
    _previousRotation = 0;
    _pointerCount = details.pointerCount;
  }

  void _update(ScaleUpdateDetails details) {
    // Rebase when a finger joins or leaves so the map stays under the touch.
    if (details.pointerCount == _pointerCount && details.scale > 0) {
      final controller = widget.transform;
      final matrix = controller.value;
      final scale = matrix.getMaxScaleOnAxis() * details.scale / _previousScale;
      final rotation = details.rotation - _previousRotation;
      controller.value = tribeMapTransform(
        worldPoint: controller.toScene(_previousFocalPoint),
        screenPoint: details.localFocalPoint,
        scale: scale.clamp(tribeMapMinScale, tribeMapMaxScale),
        angle: tribeMapAngle(matrix) + (_pointerCount > 1 ? rotation : 0),
      );
    }
    _previousFocalPoint = details.localFocalPoint;
    _previousScale = math.max(details.scale, .001);
    _previousRotation = details.rotation;
    _pointerCount = details.pointerCount;
  }

  void _scroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final controller = widget.transform;
      final matrix = controller.value;
      final scale = matrix.getMaxScaleOnAxis() * math.exp(-event.scrollDelta.dy / 200);
      controller.value = tribeMapTransform(
        worldPoint: controller.toScene(event.localPosition),
        screenPoint: event.localPosition,
        scale: scale.clamp(tribeMapMinScale, tribeMapMaxScale),
        angle: tribeMapAngle(matrix),
      );
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerSignal: _scroll,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: _start,
      onScaleUpdate: _update,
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
  );
}

/// Keeps labels and castle art upright while their positions rotate with the map.
class TribeMapUpright extends StatelessWidget {
  const TribeMapUpright({
    super.key,
    required this.transform,
    required this.anchor,
    required this.child,
  });

  final TransformationController transform;
  final Offset anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Matrix4>(
    valueListenable: transform,
    child: child,
    builder: (_, matrix, child) => Transform(
      origin: anchor,
      transform: Matrix4.rotationZ(-tribeMapAngle(matrix)),
      child: child,
    ),
  );
}
