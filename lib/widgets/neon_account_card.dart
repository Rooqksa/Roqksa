// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'room_member_avatar.dart';

class NeonAccountCard extends StatelessWidget {
  const NeonAccountCard({
    super.key,
    required this.details,
    this.photo,
    this.vipFrameColor,
  });

  static const blue = Color(0xFF478AFF);
  static const cyan = Color(0xFF83DEFF);
  static const ink = Color(0xFFF0F6FF);
  static const muted = Color(0xFFB5C5DC);

  final Widget details;
  final String? photo;
  final Color? vipFrameColor;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const _ChamferClipper(),
    child: Material(
      color: const Color(0xFF030509),
      child: CustomPaint(
        foregroundPainter: const _NeonBorder(),
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [Color(0xFF0B172C), Color(0xFF030509), Color(0xFF070D17)],
              stops: [0, .48, 1],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final avatarSize = math.min(constraints.maxWidth * .37, 158.0);
                return Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    SizedBox.square(
                      dimension: avatarSize,
                      child: CustomPaint(
                        foregroundPainter: _AvatarOrbit(vipFrameColor),
                        child: Padding(
                          padding: EdgeInsets.all(avatarSize * .145),
                          child: ClipOval(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      colors: [Color(0xFF132137), Color(0xFF070A10)],
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Icon(Icons.person_outline_rounded,
                                      color: Color(0xFF91A1BB), size: 58),
                                  ),
                                ),
                                if (RoomMemberAvatar.hasPhoto(photo))
                                  Image.network(
                                    photo!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: details),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

Path _chamfered(Rect rect) {
  final cut = math.min(13.0, rect.shortestSide / 4);
  return Path()
    ..moveTo(rect.left + cut, rect.top)
    ..lineTo(rect.right - cut, rect.top)
    ..lineTo(rect.right, rect.top + cut)
    ..lineTo(rect.right, rect.bottom - cut)
    ..lineTo(rect.right - cut, rect.bottom)
    ..lineTo(rect.left + cut, rect.bottom)
    ..lineTo(rect.left, rect.bottom - cut)
    ..lineTo(rect.left, rect.top + cut)
    ..close();
}

class _ChamferClipper extends CustomClipper<Path> {
  const _ChamferClipper();

  @override
  Path getClip(Size size) => _chamfered(Offset.zero & size);

  @override
  bool shouldReclip(_ChamferClipper oldClipper) => false;
}

class _NeonBorder extends CustomPainter {
  const _NeonBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1);
    final path = _chamfered(rect);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xA52D6CFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [NeonAccountCard.cyan, Color(0xFF224F9D), NeonAccountCard.cyan],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(_NeonBorder oldDelegate) => false;
}

class _AvatarOrbit extends CustomPainter {
  const _AvatarOrbit(this.vipColor);

  final Color? vipColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .355;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = vipColor ?? const Color(0xFF345985)
        ..style = PaintingStyle.stroke
        ..strokeWidth = vipColor == null ? 1 : 2.5,
    );

    final orbit = Rect.fromCircle(center: center, radius: radius * 1.17);
    const start = -1.65;
    const sweep = 3.75;
    canvas.drawArc(
      orbit, start, sweep, false,
      Paint()
        ..color = const Color(0xC32B6FFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawArc(
      orbit, start, sweep, false,
      Paint()
        ..shader = const SweepGradient(
          colors: [NeonAccountCard.blue, NeonAccountCard.cyan, Color(0x003C68FD),
            Color(0x003C68FD), NeonAccountCard.blue],
          stops: [0, .23, .39, .64, 1],
        ).createShader(orbit)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2,
    );
    canvas.drawArc(
      orbit.inflate(radius * .12), -.95, 2.35, false,
      Paint()
        ..color = const Color(0x8C4289FF)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_AvatarOrbit oldDelegate) => oldDelegate.vipColor != vipColor;
}
