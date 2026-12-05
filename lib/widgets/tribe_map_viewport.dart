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

/// The viewport and terrain share one world-to-screen matrix. Only the
/// transformed scene participates in map gestures, leaving the HUD fixed.
class TribeMapViewport extends StatefulWidget {
  const TribeMapViewport({
    super.key,
    required this.transform,
    required this.sceneSize,
    required this.onInteractionStart,
    required this.child,
  });

  final TransformationController transform;
  final double sceneSize;
  final VoidCallback onInteractionStart;
  final Widget child;

  @override
  State<TribeMapViewport> createState() => _TribeMapViewportState();
}

class _TribeMapViewportState extends State<TribeMapViewport> {
  Offset _anchor = Offset.zero;
  double _startScale = 1;

  void _start(ScaleStartDetails details) {
    widget.onInteractionStart();
    _anchor = widget.transform.toScene(details.localFocalPoint);
    _startScale = widget.transform.value.getMaxScaleOnAxis();
  }

  void _update(ScaleUpdateDetails details) {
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
      widget.onInteractionStart();
      final controller = widget.transform;
      final current = controller.value;
      final scale =
          current.getMaxScaleOnAxis() * math.exp(-event.scrollDelta.dy / 200);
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
