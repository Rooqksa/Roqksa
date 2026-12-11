// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../screens/palace_screen.dart';
import '../services/palace_service.dart';

class PalaceWorldMarker extends StatefulWidget {
  const PalaceWorldMarker({
    super.key,
    required this.canCommand,
    required this.clock,
  });

  final bool canCommand;
  final ValueListenable<DateTime> clock;

  @override
  State<PalaceWorldMarker> createState() => _PalaceWorldMarkerState();
}

class _PalaceWorldMarkerState extends State<PalaceWorldMarker>
    with SingleTickerProviderStateMixin {
  final _sites = const PalaceService().objectives();

  late final _wind = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wind.stop();
      _wind.value = 0;
    } else if (!_wind.isAnimating) {
      _wind.repeat();
    }
  }

  @override
  void dispose() {
    _wind.dispose();
    super.dispose();
  }

  static const _anchors = {
    PalaceSite.palace: Offset(.50, .52),
    PalaceSite.north: Offset(.11, .305),
    PalaceSite.east: Offset(.89, .305),
    PalaceSite.south: Offset(.925, .695),
    PalaceSite.west: Offset(.055, .695),
  };

  void _open(PalaceSite site) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) =>
          PalaceSiteSheet(site: site, canCommand: widget.canCommand),
    );
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<Map<String, PalaceOccupation>>(
        stream: _sites,
        builder: (context, state) => Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: Image.asset(PalaceService.artwork, fit: BoxFit.fill),
            ),
            IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _PalaceFlagPainter(_wind)),
              ),
            ),
            for (final anchor in _anchors.entries)
              Align(
                alignment: Alignment(
                  anchor.value.dx * 2 - 1,
                  anchor.value.dy * 2 - 1,
                ),
                child: ValueListenableBuilder<DateTime>(
                  valueListenable: widget.clock,
                  builder: (context, now, child) {
                    final site = anchor.key;
                    final owner = state.data?[site.name]?.ownerAt(now);
                    return Tooltip(
                      message: owner == null
                          ? site.label
                          : '${site.label} · $owner',
                      child: Material(
                        color: const Color(0xF2143027),
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: owner == null
                                ? const Color(0xFFD1AB67)
                                : const Color(0xFF9CE3AF),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _open(site),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  site.label,
                                  style: const TextStyle(
                                    color: Color(0xFFFFE8B3),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (owner != null)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 95,
                                    ),
                                    child: Text(
                                      owner,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF9CE3AF),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      );
}

class _PalaceFlagPainter extends CustomPainter {
  _PalaceFlagPainter(this.wind) : super(repaint: wind);

  final Animation<double> wind;

  static const _flags = [
    (Offset(.167, .230), Color(0xFF922724)),
    (Offset(.818, .230), Color(0xFF1D5395)),
    (Offset(.123, .604), Color(0xFF2D6C3F)),
    (Offset(.851, .605), Color(0xFF673883)),
    (Offset(.500, .515), Color(0xFFD69D2B)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width;
    final phase = wind.value * 2 * math.pi;
    final paint = Paint();
    for (var index = 0; index < _flags.length; index++) {
      final (anchor, color) = _flags[index];
      final base = Offset(anchor.dx * size.width, anchor.dy * size.height);
      final hoist = base - Offset(0, scale * .049);
      paint.color = const Color(0xFF654827);
      paint.strokeWidth = scale * .0036;
      canvas.drawLine(base, hoist - Offset(0, scale * .006), paint);
      paint.color = const Color(0xFFFFD483);
      canvas.drawCircle(hoist - Offset(0, scale * .006), scale * .0032, paint);
      final cycle = phase + index * 1.37;
      final gold = index == _flags.length - 1;
      final length = scale * (gold ? .084 : .068);
      final height = scale * (gold ? .034 : .027);

      Offset edge(double u, bool low) {
        final wave = math.sin(cycle - u * 7.5);
        final droop = u * (.33 + .37 * wave);
        return hoist +
            Offset(
              length * u * (1 + u * .075 * math.cos(cycle - u * 6)),
              height * (droop + (low ? 1 - .27 * u : 0)),
            );
      }

      const divisions = 21;
      for (var segment = 0; segment < divisions; segment++) {
        final start = segment / divisions;
        final end = (segment + 1.05) / divisions;
        final light = math.cos(cycle - start * 7.5);
        paint.color = light > 0
            ? Color.lerp(color, const Color(0xFFFFE3A5), light * start * .31)!
            : Color.lerp(color, const Color(0xFF241514), -light * start * .34)!;
        final strip = Path()
          ..addPolygon([
            edge(start, false),
            edge(end, false),
            edge(end, true),
            edge(start, true),
          ], true);
        canvas.drawPath(strip, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_PalaceFlagPainter oldDelegate) =>
      wind != oldDelegate.wind;
}
