// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'burgundy_theme.dart';
import 'room_thumbnail.dart';

enum RoomStyle {
  burgundy('١ · الخمري', null, Color(0xFFF1C38D)),
  terrain('٦ · تضاريس مضيئة', 'terrain'),
  film('٧ · شريط سينمائي', 'film'),
  wave('٢ · الموج', null, Color(0xFF25E4D0)),
  castle('٣ · القلعة', null, Color(0xFFF6CC78));

  const RoomStyle(this.label, this.assetName, [this.interfaceAccent]);

  final String label;
  final String? assetName;
  final Color? interfaceAccent;
}

enum _RoomStyleMenu { burgundy, terrain, film, interface }

class RoomStylePicker extends StatelessWidget {
  const RoomStylePicker({super.key, required this.style});

  final ValueNotifier<RoomStyle> style;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<RoomStyle>(
        valueListenable: style,
        builder: (context, current, child) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: PopupMenuButton<_RoomStyleMenu>(
              tooltip: 'تغيير الشكل',
              position: PopupMenuPosition.under,
              constraints: const BoxConstraints(minWidth: 224, maxWidth: 280),
              onSelected: (option) {
                switch (option) {
                  case _RoomStyleMenu.burgundy:
                    style.value = RoomStyle.burgundy;
                  case _RoomStyleMenu.terrain:
                    style.value = RoomStyle.terrain;
                  case _RoomStyleMenu.film:
                    style.value = RoomStyle.film;
                  case _RoomStyleMenu.interface:
                    _chooseInterface(context);
                }
              },
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: _RoomStyleMenu.burgundy,
                  checked: current == RoomStyle.burgundy,
                  child: Text(RoomStyle.burgundy.label),
                ),
                CheckedPopupMenuItem(
                  value: _RoomStyleMenu.terrain,
                  checked: current == RoomStyle.terrain,
                  child: Text(RoomStyle.terrain.label),
                ),
                CheckedPopupMenuItem(
                  value: _RoomStyleMenu.film,
                  checked: current == RoomStyle.film,
                  child: Text(RoomStyle.film.label),
                ),
                const PopupMenuDivider(),
                CheckedPopupMenuItem(
                  value: _RoomStyleMenu.interface,
                  checked:
                      current == RoomStyle.wave || current == RoomStyle.castle,
                  child: const Text('تغيير الواجهة'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.palette_outlined,
                      size: 18,
                      color: Color(0xFFFFC86B),
                    ),
                    SizedBox(width: 7),
                    Text('تغيير الشكل'),
                    Icon(Icons.expand_more, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Future<void> _chooseInterface(BuildContext context) async {
    final selected = await showDialog<RoomStyle>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SimpleDialog(
          title: const Text('تغيير الواجهة'),
          children: [
            for (final option in [RoomStyle.wave, RoomStyle.castle])
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(option),
                child: Row(
                  children: [
                    Icon(
                      option == RoomStyle.wave
                          ? Icons.graphic_eq
                          : Icons.castle,
                      color: option.interfaceAccent,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(option.label)),
                    if (option == style.value) const Icon(Icons.check_rounded),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    if (context.mounted && selected != null) style.value = selected;
  }
}

class StyledRoomCard extends StatelessWidget {
  const StyledRoomCard({
    super.key,
    required this.style,
    required this.palette,
    required this.room,
    required this.listeners,
    required this.support,
    required this.title,
    required this.onOpen,
    this.featured = false,
  });

  static const _accents = [
    Color(0xFFFFCC80),
    Color(0xFFD5A9FF),
    Color(0xFF80E2DE),
  ];

  final ValueListenable<RoomStyle> style;
  final int palette;
  final Map<String, dynamic> room;
  final int? listeners;
  final int? support;
  final String title;
  final VoidCallback onOpen;
  final bool featured;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<RoomStyle>(
        valueListenable: style,
        builder: (context, current, child) => _buildCard(current),
      );

  Widget _buildCard(RoomStyle current) {
    if (current == RoomStyle.burgundy) return _burgundyCard();
    final interfaceAccent = current.interfaceAccent;
    if (interfaceAccent != null) {
      return _interfaceCard(current, interfaceAccent);
    }
    final cinematic = current == RoomStyle.film;
    final accent = cinematic ? _accents.first : _accents[palette];
    final photo = room['photoBytes'];
    final url = room['photoUrl'];
    final cover = 'assets/rooms/popular/${current.assetName}-$palette.webp';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFF191727),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: accent.withValues(alpha: .36)),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                cover,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            if (cinematic)
              Positioned.fill(
                child: _roomPhoto(photo, url is String ? url : null),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin:
                        cinematic ? Alignment.topCenter : Alignment.centerLeft,
                    end: cinematic
                        ? Alignment.bottomCenter
                        : Alignment.centerRight,
                    colors: cinematic
                        ? const [Color(0x30201524), Color(0xEF110D17)]
                        : const [
                            Color(0xE6100D18),
                            Color(0xCF100D18),
                            Color(0x14100D18),
                          ],
                    stops: cinematic ? null : const [0, .54, 1],
                  ),
                ),
              ),
            ),
            if (cinematic)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                child: _FilmEdge(color: accent),
              ),
            IgnorePointer(
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  cinematic ? 28 : 14,
                  cinematic ? 54 : 14,
                  14,
                  14,
                ),
                child: Row(
                  children: [
                    if (!cinematic) ...[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: RoomThumbnail(
                            bytes: photo is Blob ? photo.bytes : null,
                            url: url is String ? url : null,
                            size: 65,
                            radius: 34,
                            color: const Color(0xFF272032),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: _details(room, accent, cinematic)),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: Semantics(
                button: true,
                label: 'دخول غرفة $title',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(onTap: onOpen),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _burgundyCard() {
    final accent = RoomStyle.burgundy.interfaceAccent!;
    final photo = room['photoUrl'];
    final cover = palette.isEven ? 'majlis' : 'riyadh';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: BurgundyTheme.panel,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: BorderSide(color: accent.withValues(alpha: .68)),
        ),
        child: InkWell(
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 144),
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                Positioned.fill(
                  child: Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      Expanded(
                        flex: 6,
                        child: SizedBox.expand(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                'assets/rooms/popular/burgundy-$cover.webp',
                                fit: BoxFit.cover,
                                excludeFromSemantics: true,
                              ),
                              _roomPhoto(room['photoBytes'],
                                  photo is String ? photo : null),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(flex: 4),
                    ],
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Color(0x07350E13),
                          Color(0x88350E13),
                          Color(0xFF350E13)
                        ],
                        stops: [.1, .46, .72],
                      ),
                    ),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: .59,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _details(room, accent, false, showLive: true),
                        const SizedBox(height: 9),
                        DecoratedBox(
                          decoration: ShapeDecoration(
                            color: const Color(0xFF5B1723),
                            shape:
                                StadiumBorder(side: BorderSide(color: accent)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            child: Text('انضمام',
                                style: TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _interfaceCard(RoomStyle current, Color accent) {
    final castle = current == RoomStyle.castle;
    final wideCover = castle && featured;
    final photo = room['photoBytes'];
    final url = room['photoUrl'];
    final thumbnail = RoomThumbnail(
      bytes: photo is Blob ? photo.bytes : null,
      url: url is String ? url : null,
      size: castle ? 76 : 64,
      radius: castle ? 12 : 18,
      color: accent.withValues(alpha: .18),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: castle ? const Color(0xFF24162D) : const Color(0xFF081E2B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: accent.withValues(alpha: castle ? .48 : .30)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Stack(
            children: [
              if (wideCover) ...[
                Positioned.fill(
                  child: Image.asset(
                    'assets/rooms/popular/film-0.webp',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                Positioned.fill(
                  child: _roomPhoto(photo, url is String ? url : null),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x1824162D), Color(0xF224162D)],
                      ),
                    ),
                  ),
                ),
              ],
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  14,
                  wideCover ? 90 : 13,
                  14,
                  13,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _details(room, accent, false, showLive: true),
                    ),
                    if (!wideCover) ...[const SizedBox(width: 12), thumbnail],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roomPhoto(Object? photo, String? url) {
    final uri = Uri.tryParse(url ?? '');
    final ImageProvider? provider = switch (photo) {
      Blob value => MemoryImage(value.bytes),
      _
          when uri != null &&
              uri.host.isNotEmpty &&
              const ['https', 'http'].contains(uri.scheme) =>
        NetworkImage(uri.toString()),
      _ => null,
    };
    return provider == null
        ? const SizedBox.shrink()
        : Image(
            image: provider,
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            excludeFromSemantics: true,
            errorBuilder: (_, error, stack) => const SizedBox.shrink(),
          );
  }

  Widget _details(
    Map<String, dynamic> room,
    Color accent,
    bool cinematic, {
    bool showLive = false,
  }) {
    final description = room['description'] as String? ?? '';
    final level = room['level'];
    return Column(
      crossAxisAlignment:
          cinematic ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (description.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFDED6E5), fontSize: 12),
          ),
        ],
        const SizedBox(height: 9),
        Wrap(
          alignment: cinematic ? WrapAlignment.end : WrapAlignment.start,
          spacing: 8,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if ((listeners ?? 0) > 0 && room['active'] != false)
              if (showLive)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.graphic_eq_rounded, color: accent, size: 15),
                      const SizedBox(width: 4),
                      Text(
                        'مباشر',
                        style: TextStyle(color: accent, fontSize: 12),
                      ),
                    ],
                  ),
                )
              else
                Text(
                  '● مباشر',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            Text(
              listeners == null ? '— مستمع' : '$listeners مستمع',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            if (support != null)
              Text(
                '$support دعم',
                style: const TextStyle(color: Color(0xFFDED6E5), fontSize: 11),
              ),
            if (level is int)
              Text(
                'مستوى $level',
                style: TextStyle(color: accent, fontSize: 11),
              ),
          ],
        ),
      ],
    );
  }
}

class _FilmEdge extends StatelessWidget {
  const _FilmEdge({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 14,
        child: ColoredBox(
          color: color.withValues(alpha: .65),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  width: 7,
                  height: 6,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1121),
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
            ],
          ),
        ),
      );
}
