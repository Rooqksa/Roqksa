// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/room_photo.dart';
import 'burgundy_room_tile.dart';

class RoomPhotoFramingDialog extends StatefulWidget {
  const RoomPhotoFramingDialog({
    super.key,
    required this.room,
    required this.title,
  });

  final Map<String, dynamic> room;
  final String title;

  @override
  State<RoomPhotoFramingDialog> createState() => _RoomPhotoFramingDialogState();
}

class _RoomPhotoFramingDialogState extends State<RoomPhotoFramingDialog> {
  late var _framing = RoomPhotoFraming.fromRoom(
    widget.room,
    fallback: RoomPhotoFraming.featured,
  );
  late var _offset = Offset(_framing.x.toDouble(), _framing.y.toDouble());

  late int _gestureZoom = _framing.zoom;
  bool _showRoomCard = false;

  void _drag(Offset delta) => _adjustPhoto(delta, _framing.zoom);

  void _adjustPhoto(Offset delta, int zoom) {
    const max = RoomPhotoFraming.maxOffset;
    setState(() {
      _offset = Offset(
        (_offset.dx + delta.dx * 200).clamp(-max, max).toDouble(),
        (_offset.dy + delta.dy * 200).clamp(-max, max).toDouble(),
      );
      _framing = _framing.copyWith(
        zoom: _boundedZoom(zoom),
        x: _offset.dx.round(),
        y: _offset.dy.round(),
      );
    });
  }

  int _boundedZoom(int zoom) =>
      zoom.clamp(RoomPhotoFraming.minZoom, RoomPhotoFraming.maxZoom).toInt();

  void _setZoom(int zoom) {
    setState(() {
      _framing = _framing.copyWith(
        zoom: _boundedZoom(zoom),
      );
    });
  }

  void _toggleFit() => setState(() {
    _framing = _framing.fill
        ? const RoomPhotoFraming(fill: false)
        : RoomPhotoFraming.featured;
    _offset = Offset(_framing.x.toDouble(), _framing.y.toDouble());
  });

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: AlertDialog(
      scrollable: true,
      title: const Text('ضبط صورة الغرفة'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BurgundyRoomTile(
              room: widget.room,
              title: widget.title,
              onOpen: null,
              featured: true,
              photoFraming: _framing,
              editorPreview: !_showRoomCard,
              onPhotoGestureStart: () => _gestureZoom = _framing.zoom,
              onPhotoGesture: (delta, scale) =>
                  _adjustPhoto(delta, (_gestureZoom * scale).round()),
            ),
            const SizedBox(height: 12),
            const Text('كبّر بإصبعين واسحب الصورة داخل الإطار.'),
            Text('حجم الصورة ${_framing.zoom}٪'),
            Semantics(
              label: 'حجم الصورة',
              child: Slider(
                min: RoomPhotoFraming.minZoom.toDouble(),
                max: RoomPhotoFraming.maxZoom.toDouble(),
                value: _framing.zoom.toDouble(),
                onChanged: (size) => _setZoom(size.round()),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                IconButton(
                  tooltip: 'تكبير الصورة',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _framing.zoom >= RoomPhotoFraming.maxZoom
                      ? null
                      : () => _setZoom(_framing.zoom + 10),
                ),
                IconButton(
                  tooltip: 'تصغير الصورة',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: _framing.zoom <= RoomPhotoFraming.minZoom
                      ? null
                      : () => _setZoom(_framing.zoom - 10),
                ),
                IconButton(
                  tooltip: 'تحريك الصورة للأعلى',
                  icon: const Icon(Icons.keyboard_arrow_up_rounded),
                  onPressed: _framing.y <= -RoomPhotoFraming.maxOffset
                      ? null
                      : () => _drag(const Offset(0, -.075)),
                ),
                IconButton(
                  tooltip: 'تحريك الصورة للأسفل',
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  onPressed: _framing.y >= RoomPhotoFraming.maxOffset
                      ? null
                      : () => _drag(const Offset(0, .075)),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: _toggleFit,
                  child: Text(_framing.fill ? 'عرض الصورة كاملة' : 'ملء الإطار بالصورة'),
                ),
                TextButton(
                  onPressed: () => setState(() => _showRoomCard = !_showRoomCard),
                  child: Text(_showRoomCard ? 'ضبط الصورة' : 'معاينة البطاقة'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _framing = RoomPhotoFraming.featured;
                    _offset = Offset(_framing.x.toDouble(), _framing.y.toDouble());
                  }),
                  child: const Text('إعادة تعيين'),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_framing),
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}
