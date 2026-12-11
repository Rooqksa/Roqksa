// ignore_for_file: deprecated_member_use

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

class _PalaceWorldMarkerState extends State<PalaceWorldMarker> {
  final _sites = const PalaceService().objectives();

  static const _anchors = {
    PalaceSite.palace: Offset(.50, .51),
    PalaceSite.north: Offset(.12, .21),
    PalaceSite.east: Offset(.88, .21),
    PalaceSite.south: Offset(.90, .78),
    PalaceSite.west: Offset(.10, .78),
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
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const RadialGradient(
                  radius: .9,
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0, .66, 1],
                ).createShader(bounds),
                child: Image.asset(PalaceService.artwork, fit: BoxFit.fill),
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
