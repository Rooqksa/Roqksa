// ignore_for_file: deprecated_member_use

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../services/tribe_market_service.dart';

class TribeMarketMapMarker extends StatelessWidget {
  const TribeMarketMapMarker({
    super.key,
    required this.castlePoint,
    required this.groundPoint,
    required this.castleName,
    required this.market,
    required this.clock,
    required this.onOpen,
  });

  final Offset castlePoint;
  final Offset? groundPoint;
  final String castleName;
  final TribeMarket market;
  final ValueListenable<DateTime> clock;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final attached = groundPoint == null;
    final point = groundPoint ?? castlePoint + const Offset(74, -12);
    final width = attached ? 46.0 : 64.0;
    return Positioned(
      left: point.dx - width / 2,
      top: point.dy - (attached ? 24 : 45),
      width: width,
      child: ValueListenableBuilder<DateTime>(
        valueListenable: clock,
        builder: (_, now, sign) =>
            market.activeAt(now) ? sign! : const SizedBox.shrink(),
        child: Semantics(
          button: true,
          label: 'سوق $castleName',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  TribeMarketService.artwork,
                  height: attached ? 30 : 44,
                  excludeFromSemantics: true,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF922E3C),
                    border: Border.all(color: const Color(0xFF88C9FF)),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const Text(
                    'سوق',
                    style: TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
