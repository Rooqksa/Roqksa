// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/room_photo.dart';
import '../widgets/burgundy_room_tile.dart';

Future<void> openRoomPhotoEditor(
  BuildContext context, {
  required DocumentReference<Map<String, dynamic>> room,
  required Map<String, dynamic> data,
  required String title,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  ThemedPageRoute(page: 'RoomPhotoEditorScreen',
    fullscreenDialog: true,
    builder: (_) => RoomPhotoEditorScreen(
      room: data,
      title: title,
      onSave: (framing) => room.update({
        'photoFraming': framing.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    ),
  ),
);

class RoomPhotoEditorScreen extends StatefulWidget {
  const RoomPhotoEditorScreen({
    super.key,
    required this.room,
    required this.title,
    required this.onSave,
  });

  final Map<String, dynamic> room;
  final String title;
  final Future<void> Function(RoomPhotoFraming framing) onSave;

  @override
  State<RoomPhotoEditorScreen> createState() => _RoomPhotoEditorScreenState();
}

class _RoomPhotoEditorScreenState extends State<RoomPhotoEditorScreen> {
  late var _framing = RoomPhotoFraming.fromRoom(
    widget.room,
    fallback: RoomPhotoFraming.featured,
  );
  late var _offset = Offset(_framing.x.toDouble(), _framing.y.toDouble());

  late int _gestureZoom = _framing.zoom;
  bool _showRoomCard = false;
  bool _saving = false;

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

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_framing);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حفظ ضبط الصورة. حاول مرة ثانية.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: BurgundyRoomsDesign.background,
      appBar: AppBar(
        backgroundColor: BurgundyRoomsDesign.header,
        foregroundColor: BurgundyRoomsDesign.ink,
        title: const Text('ضبط صورة الغرفة'),
        leading: IconButton(
          tooltip: 'إلغاء',
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        actions: [
          IconButton(
            tooltip: 'حفظ',
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: IgnorePointer(
                        ignoring: _saving,
                        child: BurgundyRoomTile(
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
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('حجم الصورة ${_framing.zoom}٪'),
                  Semantics(
                    label: 'حجم الصورة',
                    child: Slider(
                      min: RoomPhotoFraming.minZoom.toDouble(),
                      max: RoomPhotoFraming.maxZoom.toDouble(),
                      value: _framing.zoom.toDouble(),
                      onChanged: _saving ? null : (size) => _setZoom(size.round()),
                    ),
                  ),
                  Wrap(
                    textDirection: TextDirection.ltr,
                    alignment: WrapAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'تصغير الصورة',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: _saving || _framing.zoom <= RoomPhotoFraming.minZoom
                            ? null
                            : () => _setZoom(_framing.zoom - 10),
                      ),
                      IconButton(
                        tooltip: 'تكبير الصورة',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: _saving || _framing.zoom >= RoomPhotoFraming.maxZoom
                            ? null
                            : () => _setZoom(_framing.zoom + 10),
                      ),
                      IconButton(
                        tooltip: 'تحريك الصورة لليسار',
                        icon: const Icon(Icons.keyboard_arrow_left_rounded),
                        onPressed: _saving || _framing.x <= -RoomPhotoFraming.maxOffset
                            ? null
                            : () => _drag(const Offset(-.075, 0)),
                      ),
                      IconButton(
                        tooltip: 'تحريك الصورة للأعلى',
                        icon: const Icon(Icons.keyboard_arrow_up_rounded),
                        onPressed: _saving || _framing.y <= -RoomPhotoFraming.maxOffset
                            ? null
                            : () => _drag(const Offset(0, -.075)),
                      ),
                      IconButton(
                        tooltip: 'تحريك الصورة للأسفل',
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        onPressed: _saving || _framing.y >= RoomPhotoFraming.maxOffset
                            ? null
                            : () => _drag(const Offset(0, .075)),
                      ),
                      IconButton(
                        tooltip: 'تحريك الصورة لليمين',
                        icon: const Icon(Icons.keyboard_arrow_right_rounded),
                        onPressed: _saving || _framing.x >= RoomPhotoFraming.maxOffset
                            ? null
                            : () => _drag(const Offset(.075, 0)),
                      ),
                    ],
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: _saving ? null : _toggleFit,
                        child: Text(_framing.fill ? 'عرض الصورة كاملة' : 'ملء الإطار بالصورة'),
                      ),
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() => _showRoomCard = !_showRoomCard),
                        child: Text(_showRoomCard ? 'ضبط الصورة' : 'معاينة البطاقة'),
                      ),
                      TextButton(
                        onPressed: _saving ? null : () => setState(() {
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
          ),
        ),
      ),
    ),
  );
}
