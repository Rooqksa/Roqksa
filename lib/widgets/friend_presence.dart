// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/member_presence_service.dart';

class FriendPresence extends StatefulWidget {
  const FriendPresence({super.key, required this.uid, this.showText = true});

  final String uid;
  final bool showText;

  @override
  State<FriendPresence> createState() => _FriendPresenceState();
}

class _FriendPresenceState extends State<FriendPresence> {
  late var _presence = MemberPresenceService.watch(widget.uid);
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant FriendPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _presence = MemberPresenceService.watch(widget.uid);
    }
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    key: ValueKey(widget.uid),
    stream: _presence,
    builder: (context, snapshot) {
      // Do not display cached activity before the server confirms access.
      if (snapshot.hasError || snapshot.data?.metadata.isFromCache != false) {
        return const SizedBox.shrink();
      }
      final data = snapshot.data?.data();
      final seen = data?['lastSeenAt'];
      if (seen is! Timestamp) return const SizedBox.shrink();
      final elapsed = DateTime.now().difference(seen.toDate());
      final online = data?['online'] == true &&
          elapsed < MemberPresenceService.onlineWindow;
      final color = online ? const Color(0xFF5CE5A3) :
          Theme.of(context).colorScheme.onSurfaceVariant;
      if (!widget.showText) {
        return online
            ? Semantics(label: 'متصل الآن', child: Icon(Icons.circle, size: 10, color: color))
            : const SizedBox.shrink();
      }
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.circle, size: 7, color: color),
        const SizedBox(width: 5),
        Flexible(child: Text(
          online ? 'متصل الآن' : formatLastSeen(elapsed),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
        )),
      ]);
    },
  );
}

String formatLastSeen(Duration elapsed) => 'آخر ظهور ${formatElapsed(elapsed)}';

String formatElapsed(Duration elapsed) {
  String unit(int count, String single, String dual, String plural, String singular) =>
      switch (count) {
        1 => single,
        2 => dual,
        <= 10 => '$count $plural',
        _ => '$count $singular',
      };

  final time = switch (elapsed.inMinutes) {
    <= 0 => 'لحظات',
    < 60 => unit(elapsed.inMinutes, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة'),
    < 1440 => unit(elapsed.inHours, 'ساعة', 'ساعتين', 'ساعات', 'ساعة'),
    _ => unit(elapsed.inDays, 'يوم', 'يومين', 'أيام', 'يومًا'),
  };
  return 'قبل $time';
}
