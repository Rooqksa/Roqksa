// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

const _gold = Color(0xFFF5CD69);
const _shieldWidth = 38.0;

class ProfileTribeBanner extends StatelessWidget {
  const ProfileTribeBanner({
    super.key,
    required this.name,
    required this.trailing,
    required this.onTap,
  });

  final String name;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                textDirection: TextDirection.rtl,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .82,
                    ),
                    child: _TribeTag(name: name, onTap: onTap),
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF8A5E26), _gold],
                          ),
                        ),
                        child: SizedBox(height: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _TribeTag extends StatelessWidget {
  const _TribeTag({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(9));
    return Semantics(
      label: 'القبيلة: $name',
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: const Color(0xFF2C1412),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: const _BannerPaint(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                textDirection: TextDirection.rtl,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: _shieldWidth,
                    child: Icon(Icons.shield_outlined, color: _gold, size: 22),
                  ),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 14, 6),
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFFFDA76),
                          fontSize: 17,
                          fontStyle: FontStyle.italic,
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
    );
  }
}

class _BannerPaint extends CustomPainter {
  const _BannerPaint();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final split = size.width - _shieldWidth;
    final namePanel = Path()
      ..moveTo(10, 0)
      ..lineTo(split + 8, 0)
      ..lineTo(split - 8, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      namePanel,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFDB2B30), Color(0xFF78131F), Color(0xFFA51C24)],
        ).createShader(rect),
    );
    final outline = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFE9A540),
          Color(0xFFFFE090),
          Color(0xFFB87928),
          _gold,
        ],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(namePanel, outline);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(.75), const Radius.circular(9)),
      outline,
    );
  }

  @override
  bool shouldRepaint(covariant _BannerPaint oldDelegate) => false;
}
