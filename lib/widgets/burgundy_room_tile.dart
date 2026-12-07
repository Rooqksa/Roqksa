// ignore_for_file: deprecated_member_use

import 'dart:ui' show ImageFilter;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/room_photo.dart';

class BurgundyRoomsDesign {
  static const background = Color(0xFF300B11);
  static const header = Color(0xFF4B161A);
  static const card = Color(0xFF3F1017);
  static const line = Color(0xFF945456);
  static const selection = Color(0xFF9C484E);
  static const ink = Color(0xFFFFE4D2);
  static const gold = Color(0xFFE8AC78);
  static const peach = Color(0xFFF2B98F);
}

class BurgundyRoomTile extends StatelessWidget {
  const BurgundyRoomTile({
    super.key,
    required this.room,
    required this.title,
    required this.onOpen,
    this.featured = false,
    this.listeners,
    this.index = 0,
    this.onFollow,
    this.following = false,
    this.photoFraming,
    this.onAdjustPhoto,
    this.onPhotoGestureStart,
    this.onPhotoGesture,
    this.editorPreview = false,
  });

  final Map<String, dynamic> room;
  final String title;
  final VoidCallback? onOpen;
  final bool featured;
  final int? listeners;
  final int index;
  final VoidCallback? onFollow;
  final bool following;
  final RoomPhotoFraming? photoFraming;
  final VoidCallback? onAdjustPhoto;
  final VoidCallback? onPhotoGestureStart;
  final void Function(Offset delta, double scale)? onPhotoGesture;
  final bool editorPreview;

  double get _photoSlope => featured ? .26 : .19;

  Widget _photo() {
    final photo = room['photoBytes'];
    final value = room['photoUrl'];
    final url = value is String ? Uri.tryParse(value) : null;
    final ImageProvider<Object>? provider = switch (photo) {
      Blob image => MemoryImage(image.bytes),
      _ when url != null && url.host.isNotEmpty &&
          (url.scheme == 'http' || url.scheme == 'https') =>
        NetworkImage(url.toString()),
      _ => null,
    };
    final fallback = Image.asset(
      featured || index.isEven
          ? 'assets/rooms/popular/burgundy-majlis.webp'
          : 'assets/rooms/popular/burgundy-riyadh.webp',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    final framing = photoFraming ?? RoomPhotoFraming.fromRoom(
      room,
      fallback: featured
          ? RoomPhotoFraming.featured
          : const RoomPhotoFraming(fill: false),
    );
    if (provider == null) return fallback;
    final framed = _framedPhoto(provider, fallback, framing);
    if (framing.fill) return framed;
    return LayoutBuilder(
      builder: (context, bounds) => ColoredBox(
        color: BurgundyRoomsDesign.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (featured)
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
                child: Image(
                  image: provider,
                  fit: BoxFit.cover,
                  color: BurgundyRoomsDesign.background.withValues(alpha: .22),
                  colorBlendMode: BlendMode.srcATop,
                  excludeFromSemantics: true,
                  errorBuilder: (_, error, stackTrace) => fallback,
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                (editorPreview ? 0 : bounds.maxWidth * _photoSlope) + 4,
                4,
                4,
                4,
              ),
              child: framed,
            ),
          ],
        ),
      ),
    );
  }

  Widget _framedPhoto(
    ImageProvider<Object> provider,
    Widget fallback,
    RoomPhotoFraming framing,
  ) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth;
        final height = bounds.maxHeight;
        final alignment = Alignment(-framing.x / 100, -framing.y / 100);
        final image = Image(
          image: provider,
          fit: framing.fill ? BoxFit.cover : BoxFit.contain,
          alignment: framing.fill ? alignment : Alignment.center,
          excludeFromSemantics: true,
          errorBuilder: (_, error, stackTrace) => fallback,
        );
        return SizedBox.expand(
          child: ClipRect(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: onPhotoGesture == null
                  ? null
                  : (_) => onPhotoGestureStart?.call(),
              onScaleUpdate: onPhotoGesture == null || width <= 0 || height <= 0
                  ? null
                  : (details) => onPhotoGesture!(
                      Offset(
                        details.focalPointDelta.dx / width,
                        details.focalPointDelta.dy / height,
                      ),
                      details.scale,
                    ),
              child: framing.fill
                  ? Transform.scale(
                      scale: framing.zoom / 100,
                      alignment: alignment,
                      child: image,
                    )
                  : Transform.translate(
                      offset: Offset(framing.x * width / 200, framing.y * height / 200),
                      child: Transform.scale(scale: framing.zoom / 100, child: image),
                    ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (editorPreview) {
      final height = (MediaQuery.sizeOf(context).height * .36)
          .clamp(140.0, 300.0)
          .toDouble();
      return Center(
        child: SizedBox(
          height: height,
          child: AspectRatio(
            aspectRatio: .94,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _photo(),
                  const IgnorePointer(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CustomPaint(painter: _RoomPhotoGuide()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final compact = MediaQuery.sizeOf(context).height < 560;
    final height = featured ? (compact ? 124.0 : 181.0) : 88.0;
    return Material(
      color: BurgundyRoomsDesign.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(featured ? 17 : 14),
        side: BorderSide(
          color: featured ? BurgundyRoomsDesign.gold : BurgundyRoomsDesign.line,
          width: featured ? 1.5 : .7,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: featured ? .61 : .52,
                heightFactor: 1,
                child: ClipPath(
                  clipper: _RoomPhotoEdge(_photoSlope),
                  child: _photo(),
                ),
              ),
            ),
          ),
          IgnorePointer(
            ignoring: onOpen == null,
            child: InkWell(
              onTap: onOpen,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: height),
                child: Align(
                  alignment: Alignment.centerLeft,
                  heightFactor: 1,
                  child: FractionallySizedBox(
                    widthFactor: featured ? .50 : .56,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            textDirection: TextDirection.ltr,
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: BurgundyRoomsDesign.selection,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: const Icon(
                                  Icons.graphic_eq_rounded,
                                  color: BurgundyRoomsDesign.ink,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: BurgundyRoomsDesign.ink,
                                    fontWeight: FontWeight.w800,
                                    fontSize: featured ? 21 : 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (listeners != null || featured)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.people_outline_rounded,
                                    color: BurgundyRoomsDesign.peach,
                                    size: 17,
                                  ),
                                  if (listeners case final count?) ...[
                                    const SizedBox(width: 5),
                                    Text('$count', style: const TextStyle(color: BurgundyRoomsDesign.ink)),
                                  ],
                                ],
                              ),
                            ),
                          if (featured) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                              decoration: BoxDecoration(
                                color: BurgundyRoomsDesign.peach,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.mic_rounded, size: 17, color: BurgundyRoomsDesign.background),
                                  SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      'دخول الغرفة',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: BurgundyRoomsDesign.background,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (onAdjustPhoto != null)
            Positioned(
              right: 6,
              top: 6,
              child: IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: BurgundyRoomsDesign.card,
                  foregroundColor: BurgundyRoomsDesign.ink,
                ),
                tooltip: 'ضبط صورة الغرفة',
                onPressed: onAdjustPhoto,
                icon: const Icon(Icons.crop_free_rounded, size: 18),
              ),
            ),
          if (onFollow != null)
            Positioned(
              right: 3,
              bottom: 3,
              child: IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: BurgundyRoomsDesign.card,
                  foregroundColor: BurgundyRoomsDesign.ink,
                  minimumSize: const Size(40, 40),
                ),
                tooltip: following ? 'إلغاء المتابعة' : 'متابعة',
                onPressed: onFollow,
                icon: Icon(following ? Icons.favorite : Icons.favorite_border, size: 18),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoomPhotoEdge extends CustomClipper<Path> {
  const _RoomPhotoEdge(this.slope);

  final double slope;

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width * slope, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_RoomPhotoEdge oldClipper) => oldClipper.slope != slope;
}


class _RoomPhotoGuide extends CustomPainter {
  const _RoomPhotoGuide();

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Paint()
      ..color = Colors.white.withValues(alpha: .55)
      ..style = PaintingStyle.stroke;
    final corners = Paint()
      ..color = BurgundyRoomsDesign.ink
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawRect(Offset.zero & size, outline);
    const length = 14.0;
    for (final dx in [0.0, size.width]) {
      for (final dy in [0.0, size.height]) {
        final corner = Offset(dx, dy);
        canvas.drawLine(
          corner,
          corner + Offset(dx == 0 ? length : -length, 0),
          corners,
        );
        canvas.drawLine(
          corner,
          corner + Offset(0, dy == 0 ? length : -length),
          corners,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RoomPhotoGuide oldDelegate) => false;
}
