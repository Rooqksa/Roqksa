import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../games/room_carrom_game.dart';

/// Claims touches that begin on the striker so the surrounding scroll view
/// cannot take over a vertical pull.
class CarromStrikerControl extends StatefulWidget {
  const CarromStrikerControl({
    super.key,
    required this.boardScale,
    required this.onAim,
    required this.onRelease,
  });

  final double boardScale;
  final ValueChanged<Offset?> onAim;
  final ValueChanged<Offset> onRelease;

  @override
  State<CarromStrikerControl> createState() => _CarromStrikerControlState();
}

class _CarromStrikerControlState extends State<CarromStrikerControl> {
  int? _pointer;
  Offset _origin = Offset.zero;

  Offset _aim(Offset position) {
    final pull = (_origin - position) * widget.boardScale;
    const limit = RoomCarromGame.maxPull;
    return Offset(
      pull.dx.clamp(-limit, limit).toDouble(),
      pull.dy.clamp(-limit, 0).toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    gestures: {
      EagerGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
            EagerGestureRecognizer.new,
            (_) {},
          ),
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (_pointer != null || event.buttons != kPrimaryButton) return;
        _pointer = event.pointer;
        _origin = event.position;
        widget.onAim(Offset.zero);
      },
      onPointerMove: (event) {
        if (event.pointer == _pointer) widget.onAim(_aim(event.position));
      },
      onPointerUp: (event) {
        if (event.pointer != _pointer) return;
        _pointer = null;
        final aim = _aim(event.position);
        widget.onAim(null);
        if (aim.dy <= -5) widget.onRelease(aim);
      },
      onPointerCancel: (event) {
        if (event.pointer != _pointer) return;
        _pointer = null;
        widget.onAim(null);
      },
      child: const SizedBox.expand(),
    ),
  );
}
