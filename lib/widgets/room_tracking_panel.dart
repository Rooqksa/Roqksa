// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/direct_chat_service.dart';
import '../services/room_tracking_service.dart';

typedef JoinTrackedRoom = Future<void> Function(String roomId);

class RoomTrackingRequestCard extends StatelessWidget {
  const RoomTrackingRequestCard({
    super.key,
    required this.name,
    this.onRespond,
  });

  final String name;
  final void Function(bool allow)? onRespond;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.visibility_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'طلب تتبّع الغرف',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('طلب منك $name السماح بتتبّع غرفك العامة'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onRespond == null ? null : () => onRespond!(true),
                  child: const Text('سماح'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: onRespond == null ? null : () => onRespond!(false),
                  child: const Text('رفض'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class RoomTrackingPanel extends StatefulWidget {
  const RoomTrackingPanel({
    required this.uid,
    required this.peer,
    required this.peerName,
    this.onJoinRoom,
    this.showLegacy = true,
  });
  final bool showLegacy;
  final String uid;
  final String peer;
  final String peerName;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<RoomTrackingPanel> createState() => _RoomTrackingPanelState();
}

class _RoomTrackingPanelState extends State<RoomTrackingPanel> {
  final _service = RoomTrackingService();
  late final _ownerSettings = _service
      .profile(widget.uid)
      .snapshots(includeMetadataChanges: true);
  late final _peerSettings = _service
      .profile(widget.peer)
      .snapshots(includeMetadataChanges: true);
  late final _incoming = _service.grant(widget.uid, widget.peer);
  late final _outgoing = _service.grant(widget.peer, widget.uid);
  late final _incomingStream = _incoming.snapshots(
    includeMetadataChanges: true,
  );
  late final _outgoingStream = _outgoing.snapshots(
    includeMetadataChanges: true,
  );
  bool _busy = false;

  Future<void> _change(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديث إعداد التتبّع.')),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _watch(
    Stream<ChatDocument> stream,
    Widget Function(Map<String, dynamic>?) builder,
  ) => StreamBuilder<ChatDocument>(
    stream: stream,
    builder: (context, snapshot) =>
        snapshot.hasData && snapshot.data?.metadata.isFromCache == false
        ? builder(snapshot.data!.data())
        : const SizedBox.shrink(),
  );

  @override
  Widget build(BuildContext context) => _watch(
    _ownerSettings,
    (owner) => _watch(
      _peerSettings,
      (peer) => _watch(
        _outgoingStream,
        (outgoing) => _watch(_incomingStream, (incoming) {
          final enabled = owner?['roomTrackingAllowed'] == true;
          final ownVersion = _service.version(owner);
          final peerVersion = _service.version(peer);
          final outgoingStatus = outgoing?['version'] == peerVersion
              ? (outgoing?['status'])
              : null;
          final incomingStatus = incoming?['version'] == ownVersion
              ? (incoming?['status'])
              : null;
          final mode = _service.mode(peer);
          final canFollow =
              mode != RoomTrackingMode.off &&
              (widget.showLegacy || peer?['roomTrackingMode'] != null);
          final following =
              canFollow &&
              (outgoingStatus == 'approved' || outgoingStatus == 'following');
          return Column(
            children: [
              if (following)
                _TrackedRoom(
                  peer: widget.peer,
                  peerName: widget.peerName,
                  onJoinRoom: widget.onJoinRoom,
                ),
              Wrap(
                spacing: 4,
                children: [
                  if (canFollow)
                    TextButton.icon(
                      onPressed: _busy || outgoingStatus == 'rejected'
                          ? null
                          : () => _change(
                              () => outgoingStatus != null
                                  ? _outgoing.delete()
                                  : _service.follow(widget.peer, widget.uid),
                            ),
                      icon: const Icon(Icons.radar),
                      label: Text(switch (outgoingStatus) {
                        'approved' || 'following' => 'إيقاف التتبّع',
                        'pending' => 'إلغاء طلب التتبّع',
                        'rejected' => 'تم رفض طلب التتبّع',
                        _ =>
                          mode == RoomTrackingMode.open
                              ? 'تتبّع'
                              : 'طلب تتبّع الروم',
                      }),
                    ),
                ],
              ),
              if (enabled && incomingStatus == 'pending')
                RoomTrackingRequestCard(
                  name: widget.peerName,
                  onRespond: _busy
                      ? null
                      : (allow) => _change(
                          () => _service.respond(
                            widget.uid,
                            widget.peer,
                            allow: allow,
                          ),
                        ),
                ),
              if (enabled && incomingStatus == 'approved')
                TextButton(
                  onPressed: _busy ? null : () => _change(_incoming.delete),
                  child: const Text('سحب إذن هذا العضو'),
                ),
            ],
          );
        }),
      ),
    ),
  );
}

class _TrackedRoom extends StatefulWidget {
  const _TrackedRoom({
    required this.peer,
    required this.peerName,
    this.onJoinRoom,
  });
  final String peer;
  final String peerName;
  final JoinTrackedRoom? onJoinRoom;

  @override
  State<_TrackedRoom> createState() => _TrackedRoomState();
}

class _TrackedRoomState extends State<_TrackedRoom> {
  late Stream<ChatDocument> _location = RoomTrackingService()
      .location(widget.peer)
      .snapshots(includeMetadataChanges: true);
  late final Timer _expiry;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    _expiry = Timer.periodic(
      const Duration(seconds: 10),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _expiry.cancel();
    super.dispose();
  }

  Future<void> _join(String roomId) async {
    setState(() => _joining = true);
    try {
      final live = await RoomTrackingService()
          .location(widget.peer)
          .get(const GetOptions(source: Source.server));
      if (live.data()?['roomId'] != roomId || !mounted) return;
      await widget.onJoinRoom?.call(roomId);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('الغرفة غير متاحة الآن.')));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<ChatDocument>(
    stream: _location,
    builder: (context, snapshot) {
      final data = snapshot.data?.metadata.isFromCache == false
          ? snapshot.data?.data()
          : null;
      final updated = data?['updatedAt'] as Timestamp?;
      final room = data?['roomId'] as String?;
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(
            () => _location = RoomTrackingService()
                .location(widget.peer)
                .snapshots(includeMetadataChanges: true),
          ),
          child: const Text('تحديث حالة الروم'),
        );
      }
      if (room == null ||
          updated == null ||
          DateTime.now().difference(updated.toDate()).inSeconds >= 100) {
        return const SizedBox.shrink();
      }
      return _RoomActivityBanner(
        key: ValueKey(room),
        roomId: room,
        peerName: widget.peerName,
        onTap: _joining || widget.onJoinRoom == null ? null : () => _join(room),
      );
    },
  );
}

class _RoomActivityBanner extends StatefulWidget {
  const _RoomActivityBanner({
    super.key,
    required this.roomId,
    required this.peerName,
    this.onTap,
  });

  final String roomId;
  final String peerName;
  final VoidCallback? onTap;

  @override
  State<_RoomActivityBanner> createState() => _RoomActivityBannerState();
}

class _RoomActivityBannerState extends State<_RoomActivityBanner> {
  late final _room = FirebaseFirestore.instance
      .collection('rooms')
      .doc(widget.roomId)
      .snapshots(includeMetadataChanges: true);

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _room,
    builder: (context, snapshot) {
      final data = snapshot.data?.metadata.isFromCache == false
          ? snapshot.data?.data()
          : null;
      final title = data?['title'];
      if (data?['visibility'] != 'public' ||
          data?['active'] != true ||
          title is! String) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Material(
          color: const Color(0xFF124540),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            dense: true,
            leading: const Icon(
              Icons.graphic_eq_rounded,
              color: Color(0xFF72E8D8),
            ),
            title: Text(
              '${widget.peerName} يدردش في $title',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: widget.onTap == null
                ? null
                : const Icon(Icons.chevron_left),
            onTap: widget.onTap,
          ),
        ),
      );
    },
  );
}
