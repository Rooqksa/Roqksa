// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';

const _ink = Color(0xFF38200C);
const _ivory = Color(0xFFFFEAC1);
const _brass = Color(0xFFD39A51);
const _wood = [Color(0xFF56301B), Color(0xFF261408)];
const _sand = [Color(0xFFFFEDC9), Color(0xFFE6C08B)];
const _gold = [Color(0xFFFFDE84), Color(0xFFE29C30)];

class NajdiHudPanel extends StatelessWidget {
  const NajdiHudPanel({
    super.key,
    required this.child,
    this.parchment = false,
    this.gold = false,
  });

  final bool parchment;
  final bool gold;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _NajdiPanelPainter(
      colors: gold
          ? _gold
          : parchment
          ? _sand
          : _wood,
      ornamented: parchment,
    ),
    child: child,
  );
}

class _NajdiPanelPainter extends CustomPainter {
  const _NajdiPanelPainter({required this.colors, required this.ornamented});

  final List<Color> colors;
  final bool ornamented;

  Path _outline(Rect rect, double cut) => Path()
    ..moveTo(rect.left + cut, rect.top)
    ..lineTo(rect.right - cut, rect.top)
    ..lineTo(rect.right, rect.top + cut)
    ..lineTo(rect.right, rect.bottom - cut)
    ..lineTo(rect.right - cut, rect.bottom)
    ..lineTo(rect.left + cut, rect.bottom)
    ..lineTo(rect.left, rect.bottom - cut)
    ..lineTo(rect.left, rect.top + cut)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 8) return;
    final bounds = (Offset.zero & size).deflate(2);
    final cut = ornamented ? 13.0 : 7.0;
    final path = _outline(bounds, cut);
    canvas.drawShadow(path, const Color(0xD341240C), 3, true);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = _brass
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawPath(
      _outline(bounds.deflate(3), cut - 2),
      Paint()
        ..color = const Color(0xFFECC181)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );
    if (!ornamented) return;
    final pattern = Path();
    for (var x = bounds.left + 16; x <= bounds.right - 24; x += 14) {
      pattern
        ..moveTo(x, bounds.top + 6)
        ..relativeLineTo(7, 6)
        ..relativeLineTo(7, -6)
        ..close();
    }
    canvas.drawPath(pattern, Paint()..color = const Color(0x4CA56522));
  }

  @override
  bool shouldRepaint(_NajdiPanelPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.ornamented != ornamented;
}

class CastleNameplate extends StatelessWidget {
  const CastleNameplate({
    super.key,
    required this.name,
    required this.level,
    this.secondary = false,
    this.showName = true,
  });

  final String name;
  final int level;
  final bool secondary;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final rank = level <= 30
        ? MaterialLocalizations.of(context).formatDecimal(level)
        : CastleRank.label(level);
    final badge = Container(
      constraints: const BoxConstraints(maxWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: _gold),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        rank,
        semanticsLabel: 'المستوى $rank',
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: _ink,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
    if (!showName) return badge;
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 3, 5, 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2D2418), Color(0xFF17120C)],
        ),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0xB3000000),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            child: Text(
              secondary ? '$name · الثانية' : name,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFFFDA68),
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 4),
          badge,
        ],
      ),
    );
  }
}

class CastleResourceBar extends StatelessWidget {
  const CastleResourceBar({super.key, required this.city});

  final TribeCity? city;

  static String _compact(int value) {
    for (final (scale, suffix) in [
      (1000000000, 'B'),
      (1000000, 'M'),
      (1000, 'K'),
    ]) {
      if (value >= scale) {
        if (value < 10000) break;
        final formatted = (value / scale).toStringAsFixed(2);
        return '${formatted.replaceFirst(RegExp(r'\.?0+$'), '')}$suffix';
      }
    }
    return value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
  }

  @override
  Widget build(BuildContext context) {
    final stock = city?.stock;
    final resources = [
      ('خشب', 'world-hud-wood', stock?.wood),
      ('حجر', 'world-hud-stone', stock?.stone),
      ('قمح', 'world-hud-wheat', stock?.food),
      ('قوات', 'tribe-shield', city?.totalUnits),
    ];
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        for (final (label, icon, amount) in resources)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Semantics(
                label: '$label ${amount ?? '—'}',
                excludeSemantics: true,
                child: NajdiHudPanel(
                  child: SizedBox(
                    height: 38,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Row(
                        textDirection: TextDirection.ltr,
                        children: [
                          Image.asset(
                            'assets/tribes/$icon.webp',
                            width: 24,
                            height: 26,
                            fit: BoxFit.contain,
                          ),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                amount == null ? '—' : _compact(amount),
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  color: _ivory,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
