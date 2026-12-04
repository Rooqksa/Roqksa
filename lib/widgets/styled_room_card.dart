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

class RoomStylePicker extends StatelessWidget {
  const RoomStylePicker({super.key, required this.style});

  final ValueNotifier<RoomStyle> style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: () => _openPicker(context),
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.palette_outlined, size: 18, color: _previewGold),
            SizedBox(width: 7),
            Text('تغيير الشكل'),
            Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
    ),
  );

  Future<void> _openPicker(BuildContext context) async {
    final selection = await showModalBottomSheet<RoomStyle>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF21111F),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: Color(0xFF654153)),
      ),
      builder: (context) => _RoomStyleSheet(current: style.value),
    );
    if (context.mounted && selection != null) style.value = selection;
  }
}

const _previewGold = Color(0xFFFFC86B);
const _roomCardStyles = [RoomStyle.burgundy, RoomStyle.terrain, RoomStyle.film];
const _roomInterfaceStyles = [RoomStyle.wave, RoomStyle.castle];

class _RoomStyleSheet extends StatefulWidget {
  const _RoomStyleSheet({required this.current});

  final RoomStyle current;

  @override
  State<_RoomStyleSheet> createState() => _RoomStyleSheetState();
}

class _RoomStyleSheetState extends State<_RoomStyleSheet> {
  RoomStyle? _selected;
  bool _showInterfaces = false;

  @override
  Widget build(BuildContext context) {
    final options = _showInterfaces ? _roomInterfaceStyles : _roomCardStyles;
    final selected = _selected ?? widget.current;
    final title = _showInterfaces ? 'تغيير الواجهة' : 'تغيير الشكل';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (_showInterfaces)
                        IconButton(
                          tooltip: 'رجوع',
                          onPressed: () =>
                              setState(() => _showInterfaces = false),
                          icon: const BackButtonIcon(),
                          color: BurgundyTheme.ink,
                        ),
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: BurgundyTheme.ink,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                        color: BurgundyTheme.ink,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (final option in options)
                        _RoomPreviewTile(
                          option: option,
                          selected: selected == option,
                          showInterface: _showInterfaces,
                          onTap: () => setState(() => _selected = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!_showInterfaces) ...[
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _showInterfaces = true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: BurgundyTheme.ink,
                        side: const BorderSide(color: BurgundyTheme.line),
                      ),
                      icon: const Icon(Icons.grid_view_rounded, size: 18),
                      label: const Text('تغيير الواجهة'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _previewGold,
                      foregroundColor: BurgundyTheme.background,
                    ),
                    onPressed: options.contains(selected)
                        ? () => Navigator.of(context).pop(selected)
                        : null,
                    child: const Text('تطبيق'),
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

class _RoomPreviewTile extends StatelessWidget {
  const _RoomPreviewTile({
    required this.option,
    required this.selected,
    required this.showInterface,
    required this.onTap,
  });

  final RoomStyle option;
  final bool selected;
  final bool showInterface;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: const Color(0xFF2D1728),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? _previewGold : const Color(0xFF654153),
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: ExcludeSemantics(
                        child: IgnorePointer(
                          child: _RoomStylePreview(
                            option: option,
                            showInterface: showInterface,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    option.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? _previewGold : BurgundyTheme.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const PositionedDirectional(
                top: 9,
                end: 9,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: _previewGold,
                  foregroundColor: BurgundyTheme.background,
                  child: Icon(Icons.check_rounded, size: 15),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _RoomStylePreview extends StatelessWidget {
  const _RoomStylePreview({required this.option, required this.showInterface});

  final RoomStyle option;
  final bool showInterface;

  @override
  Widget build(BuildContext context) {
    final accent = option.interfaceAccent ?? _previewGold;
    final castle = option == RoomStyle.castle;
    return ColoredBox(
      color: switch (option) {
        RoomStyle.wave => const Color(0xFF0C353F),
        RoomStyle.castle => const Color(0xFF38213E),
        _ => const Color(0xFF180E19),
      },
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 306,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showInterface)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 13),
                      child: Row(
                        children: [
                          Icon(
                            castle ? Icons.castle_outlined : Icons.graphic_eq,
                            color: accent,
                            size: 26,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'الغرف',
                            style: TextStyle(
                              color: accent,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  _sampleCard('مجلس نجدي', 0, 32),
                  if (showInterface) _sampleCard('ليل الرياض', 1, 75),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sampleCard(String title, int palette, int listeners) =>
      StyledRoomCard(
        style: AlwaysStoppedAnimation(option),
        palette: palette,
        room: const {'description': 'غرفة صوتية'},
        listeners: listeners,
        support: null,
        title: title,
        featured: palette == 0,
        onOpen: () {},
      );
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
                    begin: cinematic
                        ? Alignment.topCenter
                        : Alignment.centerLeft,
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
                              _roomPhoto(
                                room['photoBytes'],
                                photo is String ? photo : null,
                              ),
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
                          Color(0xFF350E13),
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
                      horizontal: 12,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _details(room, accent, false, showLive: true),
                        const SizedBox(height: 9),
                        DecoratedBox(
                          decoration: ShapeDecoration(
                            color: const Color(0xFF5B1723),
                            shape: StadiumBorder(
                              side: BorderSide(color: accent),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            child: Text(
                              'انضمام',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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
      crossAxisAlignment: cinematic
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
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
