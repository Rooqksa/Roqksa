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
  late var _framing = RoomPhotoFraming.fromRoom(widget.room);
  late var _offset = Offset(_framing.x.toDouble(), _framing.y.toDouble());

  void _drag(Offset delta) {
    const max = RoomPhotoFraming.maxOffset;
    setState(() {
      _offset = Offset(
        (_offset.dx + delta.dx * 200).clamp(-max, max).toDouble(),
        (_offset.dy + delta.dy * 200).clamp(-max, max).toDouble(),
      );
      _framing = _framing.copyWith(x: _offset.dx.round(), y: _offset.dy.round());
    });
  }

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
              onPhotoPan: _drag,
            ),
            const SizedBox(height: 12),
            const Text('اسحب الصورة لضبط مكانها.'),
            Text('حجم الصورة ${_framing.zoom}٪'),
            Semantics(
              label: 'حجم الصورة',
              child: Slider(
                min: RoomPhotoFraming.minZoom.toDouble(),
                max: RoomPhotoFraming.maxZoom.toDouble(),
                value: _framing.zoom.toDouble(),
                onChanged: (size) =>
                    setState(() => _framing = _framing.copyWith(zoom: size.round())),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _framing = const RoomPhotoFraming(zoom: 100);
                _offset = Offset.zero;
              }),
              child: const Text('عرض الصورة كاملة'),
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
