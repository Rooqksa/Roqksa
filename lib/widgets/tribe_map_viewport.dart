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
    required this.onInteractionStart,
    this.onFollowGesture,
    required this.child,
  });

  final TransformationController transform;
  final double sceneSize;
  final VoidCallback onInteractionStart;
  final ValueChanged<({Offset orbitDelta, double zoomFactor})>? onFollowGesture;
  final Widget child;

  @override
  State<TribeMapViewport> createState() => _TribeMapViewportState();
}

class _TribeMapViewportState extends State<TribeMapViewport> {
  Offset _anchor = Offset.zero;
  double _startScale = 1;
  Offset _previousFocalPoint = Offset.zero;
  double _previousScale = 1;
  int _pointerCount = 0;
  bool _wasFollowing = false;

  void _start(ScaleStartDetails details) {
    _previousFocalPoint = details.localFocalPoint;
    _previousScale = 1;
    _pointerCount = details.pointerCount;
    _wasFollowing = widget.onFollowGesture != null;
    if (_wasFollowing) return;
    widget.onInteractionStart();
    _anchor = widget.transform.toScene(details.localFocalPoint);
    _startScale = widget.transform.value.getMaxScaleOnAxis();
  }

  void _update(ScaleUpdateDetails details) {
    final followGesture = widget.onFollowGesture;
    if (followGesture != null) {
      // A pointer being added or lifted changes the focal point abruptly.
      if (details.pointerCount == _pointerCount) {
        if (_pointerCount == 1) {
          followGesture((
            orbitDelta: details.localFocalPoint - _previousFocalPoint,
            zoomFactor: 1,
          ));
        } else if (_pointerCount > 1 &&
            _previousScale > 0 &&
            details.scale > 0) {
          followGesture((
            orbitDelta: Offset.zero,
            zoomFactor: details.scale / _previousScale,
          ));
        }
      }
      _previousFocalPoint = details.localFocalPoint;
      _previousScale = details.scale;
      _pointerCount = details.pointerCount;
      return;
    }
    if (_wasFollowing) {
      _anchor = widget.transform.toScene(details.localFocalPoint);
      _startScale =
          widget.transform.value.getMaxScaleOnAxis() /
          math.max(details.scale, .001);
      _wasFollowing = false;
    }
    widget.transform.value = tribeMapTransform(
      worldPoint: _anchor,
      screenPoint: details.localFocalPoint,
      scale: (_startScale * details.scale).clamp(
        tribeMapMinScale,
        tribeMapMaxScale,
      ),
    );
  }

  void _scroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final factor = math.exp(-event.scrollDelta.dy / 200);
      final followGesture = widget.onFollowGesture;
      if (followGesture != null) {
        followGesture((orbitDelta: Offset.zero, zoomFactor: factor));
        return;
      }
      widget.onInteractionStart();
      final controller = widget.transform;
      final scale = controller.value.getMaxScaleOnAxis() * factor;
      controller.value = tribeMapTransform(
        worldPoint: controller.toScene(event.localPosition),
        screenPoint: event.localPosition,
        scale: scale.clamp(tribeMapMinScale, tribeMapMaxScale),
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
