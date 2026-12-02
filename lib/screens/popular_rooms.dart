// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../widgets/room_thumbnail.dart';

class PopularRooms extends StatefulWidget {
  const PopularRooms({super.key, required this.onOpen});

  final void Function(String name, {int? seatCount, String? roomId}) onOpen;

  @override
  State<PopularRooms> createState() => _PopularRoomsState();
}

typedef _Entry = ({
  QueryDocumentSnapshot<Map<String, dynamic>> room,
  int present,
  int support,
});

enum _RoomStyle {
  terrain('٦ · تضاريس مضيئة', 'terrain'),
  film('٧ · شريط سينمائي', 'film');

  const _RoomStyle(this.label, this.assetName);

  final String label;
  final String assetName;
}

class _PopularRoomsState extends State<PopularRooms> {
  late var _rooms = _load();
  late final Timer _timer;
  bool _loading = false;
  _RoomStyle? _style;
  static const _styleKey = 'roqksa.popularRooms.style';

  _RoomStyle _selectedStyle(BuildContext context) =>
      _style ??
      (PageStorage.maybeOf(context)?.readState(context, identifier: _styleKey)
          as _RoomStyle?) ??
      _RoomStyle.terrain;

  Widget _stylePicker(BuildContext context, _RoomStyle style) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
    child: Align(
      alignment: Alignment.centerRight,
      child: PopupMenuButton<_RoomStyle>(
        tooltip: 'تغيير الشكل',
        initialValue: style,
        onSelected: (next) {
          PageStorage.maybeOf(
            context,
          )?.writeState(context, next, identifier: _styleKey);
          setState(() => _style = next);
        },
        itemBuilder: (_) => [
          for (final option in _RoomStyle.values)
            CheckedPopupMenuItem(
              value: option,
              checked: option == style,
              child: Text(option.label),
            ),
        ],
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.palette_outlined, size: 18, color: Color(0xFFFFC86B)),
              SizedBox(width: 7),
              Text('تغيير الشكل'),
              Icon(Icons.expand_more, size: 18),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (ModalRoute.isCurrentOf(context) == true) unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<List<_Entry>> _load() async {
    final rooms = await FirebaseFirestore.instance
        .collection('rooms')
        .where('visibility', isEqualTo: 'public')
        .get(const GetOptions(source: Source.server));
    final active = rooms.docs
        .where((room) => room.data()['active'] == true)
        .toList();
    final fresh = Timestamp.fromDate(
      DateTime.now().subtract(const Duration(seconds: 100)),
    );
    final entries = <_Entry>[];

    Future<_Entry?> countPresent(
      QueryDocumentSnapshot<Map<String, dynamic>> room,
    ) async {
      final AggregateQuerySnapshot count;
      try {
        count = await room.reference
            .collection('participants')
            .where('lastSeenAt', isGreaterThanOrEqualTo: fresh)
            .count()
            .get();
      } on FirebaseException catch (error) {
        if (error.code == 'permission-denied') return null;
        rethrow;
      }
      final present = count.count ?? 0;
      if (present == 0) return null;
      final support = room.data()['supportCount'];
      return (
        room: room,
        present: present,
        support: support is int && support > 0 ? support : 0,
      );
    }

    for (var index = 0; index < active.length; index += 12) {
      final group = active.getRange(index, math.min(index + 12, active.length));
      final results = await Future.wait(group.map(countPresent));
      entries.addAll(results.whereType<_Entry>());
    }

    int score(_Entry room) => room.present * 3 + room.support;
    return entries..sort((a, b) {
      final byScore = score(b).compareTo(score(a));
      if (byScore != 0) return byScore;
      final byPresence = b.present.compareTo(a.present);
      return byPresence == 0 ? a.room.id.compareTo(b.room.id) : byPresence;
    });
  }

  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;
    final next = _load();
    setState(() => _rooms = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder handles the refresh error.
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _selectedStyle(context);
    return Column(
      children: [
        _stylePicker(context, style),
        Expanded(
          child: FutureBuilder(
            future: _rooms,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: _refresh,
                    child: const Text(
                      'تعذر تحميل الغرف الشائعة. إعادة المحاولة',
                    ),
                  ),
                );
              }
              final rooms = snapshot.data;
              if (rooms == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 88),
                  itemCount: rooms.isEmpty ? 1 : rooms.length,
                  itemBuilder: (context, index) {
                    if (rooms.isEmpty) {
                      return const ListTile(
                        title: Text('لا توجد غرف عامة نشطة حاليًا.'),
                      );
                    }
                    final entry = rooms[index];
                    final name =
                        entry.room.data()['title'] as String? ?? 'غرفة';
                    return _PopularRoomCard(
                      style: style,
                      palette: index % 3,
                      entry: entry,
                      title: name,
                      onOpen: () => widget.onOpen(
                        name,
                        roomId: entry.room.id,
                        seatCount: entry.room.data()['seatCount'] as int?,
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PopularRoomCard extends StatelessWidget {
  const _PopularRoomCard({
    required this.style,
    required this.palette,
    required this.entry,
    required this.title,
    required this.onOpen,
  });

  static const _accents = [
    Color(0xFFFFCC80),
    Color(0xFFD5A9FF),
    Color(0xFF80E2DE),
  ];

  final _RoomStyle style;
  final int palette;
  final _Entry entry;
  final String title;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final cinematic = style == _RoomStyle.film;
    final accent = cinematic ? _accents.first : _accents[palette];
    final room = entry.room.data();
    final photo = room['photoBytes'];
    final url = room['photoUrl'] as String?;
    final cover = 'assets/rooms/popular/${style.assetName}-$palette.webp';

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
            if (cinematic) Positioned.fill(child: _roomPhoto(photo, url)),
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
                            url: url,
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

  Widget _details(Map<String, dynamic> room, Color accent, bool cinematic) {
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
            Text(
              '● مباشر',
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '${entry.present} مستمع',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            Text(
              '${entry.support} دعم',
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
