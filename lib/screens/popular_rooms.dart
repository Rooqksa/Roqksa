// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../widgets/styled_room_card.dart';

import 'package:flutter/foundation.dart';

class PopularRooms extends StatefulWidget {
  const PopularRooms({super.key, required this.onOpen, required this.style});

  final ValueListenable<RoomStyle> style;

  final void Function(String name, {int? seatCount, String? roomId}) onOpen;

  @override
  State<PopularRooms> createState() => _PopularRoomsState();
}

typedef _Entry = ({
  QueryDocumentSnapshot<Map<String, dynamic>> room,
  int present,
  int support,
});

class _PopularRoomsState extends State<PopularRooms> {
  late var _rooms = _load();
  late final Timer _timer;
  bool _loading = false;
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
      if (present == 0 && room.data()['staffPinned'] != true) return null;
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
      final pinnedA = a.room.data()['staffPinned'] == true ? 1 : 0;
      final pinnedB = b.room.data()['staffPinned'] == true ? 1 : 0;
      final byPin = pinnedB.compareTo(pinnedA);
      if (byPin != 0) return byPin;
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
  Widget build(BuildContext context) => FutureBuilder(
    future: _rooms,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: _refresh,
            child: const Text('تعذر تحميل الغرف الشائعة. إعادة المحاولة'),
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
            final name = entry.room.data()['title'] as String? ?? 'غرفة';
            return StyledRoomCard(
              style: widget.style,
              palette: index % 3,
              featured: index == 0,
              room: entry.room.data(),
              listeners: entry.present,
              support: entry.support,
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
  );
}
