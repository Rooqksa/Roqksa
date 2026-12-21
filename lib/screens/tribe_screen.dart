// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/room_service.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/room_thumbnail.dart';
import '../widgets/room_tribe_design.dart';
import 'room_screen.dart';
import '../services/tribe_service.dart';
import '../services/tribe_army_service.dart';
import '../widgets/tribe_controls.dart';
import '../widgets/tribe_army_panel.dart';
import '../widgets/tribe_shield_design.dart';

class TribeScreen extends StatefulWidget {
  const TribeScreen({super.key, required this.id, this.onJoinRoom});

  final String id;
  final Future<void> Function(String roomId)? onJoinRoom;

  @override
  State<TribeScreen> createState() => _TribeScreenState();
}

class _TribeScreenState extends State<TribeScreen> {
  final _service = const TribeService();
  late final _setup = const TribeArmyService().watch(widget.id);
  late Future<TribeDetails> _details = _service.details(widget.id);
  bool _saving = false;
  String? _leaderUid;
  Future<QueryDocumentSnapshot<Map<String, dynamic>>?>? _publicRoom;

  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> _roomFor(Tribe tribe) {
    if (_leaderUid != tribe.leaderUid) {
      _leaderUid = tribe.leaderUid;
      _publicRoom = RoomService().findPublicRoomForHost(tribe.leaderUid);
    }
    return _publicRoom!;
  }

  Future<void> _openRoom(String roomId, String title, int? seats) async {
    try {
      final join = widget.onJoinRoom;
      if (join != null) {
        await join(roomId);
      } else {
        final snapshot = await FirebaseFirestore.instance
            .collection('rooms')
            .doc(roomId)
            .get(const GetOptions(source: Source.server));
        if (!mounted) return;
        if (snapshot.data()?['active'] != true ||
            snapshot.data()?['visibility'] != 'public') {
          throw StateError('الغرفة غير متاحة الآن.');
        }
        await Navigator.of(context).push<void>(
          ThemedPageRoute(page: 'RoomScreen',
            builder: (_) => RoomScreen(
              roomName: title,
              roomId: roomId,
              initialSeatCount: seats,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('غرفة القبيلة غير متاحة الآن.')),
        );
      }
    }
  }

  void _reload() {
    if (mounted) setState(() => _details = _service.details(widget.id));
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : 'تعذر إكمال الطلب.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _leave() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('مغادرة القبيلة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('مغادرة'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted)
      await _perform(() => _service.leave(widget.id));
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: StreamBuilder<TribeArmySetup?>(
      stream: _setup,
      builder: (context, setup) {
        return Theme(
          data: tribeShieldTheme(Theme.of(context)),
          child: _page(setup),
        );
      },
    ),
  );

  Widget _page(AsyncSnapshot<TribeArmySetup?> setup) => Scaffold(
    appBar: AppBar(title: const Text('القبيلة')),
    body: FutureBuilder<TribeDetails>(
      future: _details,
      builder: (context, snapshot) {
        final details = snapshot.data;
        if (snapshot.hasError) {
          return Center(
            child: OutlinedButton(
              onPressed: _reload,
              child: const Text('إعادة تحميل القبيلة'),
            ),
          );
        }
        if (details == null)
          return const Center(child: CircularProgressIndicator());
        final tribe = details.tribe;
        final leader =
            tribe.leaderUid == FirebaseAuth.instance.currentUser?.uid;
        final localizations = MaterialLocalizations.of(context);
        return DecoratedBox(
          decoration: const BoxDecoration(gradient: roomTribeBackground),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      children: [
                        Row(
                          children: [
                            const RoomTribeShield(size: 84),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                tribe.name,
                                style: const TextStyle(
                                  color: roomTribeInk,
                                  fontSize: 27,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: roomTribeBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'المستوى ${tribe.level}',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const VerticalDivider(
                                width: 1,
                                color: roomTribeBorder,
                              ),
                              Expanded(
                                child: Text(
                                  '${tribe.memberUids.length} / ${tribe.maxMembers}',
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.ltr,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FutureBuilder<
                          QueryDocumentSnapshot<Map<String, dynamic>>?
                        >(
                          future: _roomFor(tribe),
                          builder: (context, snapshot) {
                            final room = snapshot.data;
                            final data = room?.data();
                            final title = data?['title'] as String?;
                            final photo = data?['photoBytes'];
                            return Card(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(color: roomTribeBorder),
                              ),
                              child: ListTile(
                                leading: RoomThumbnail(
                                  size: 55,
                                  color: roomTribeSurface,
                                  bytes: photo is Blob ? photo.bytes : null,
                                  url: data?['photoUrl'] as String?,
                                ),
                                title: const Text('غرفة القبيلة'),
                                subtitle: Text(
                                  title ??
                                      (snapshot.connectionState ==
                                              ConnectionState.waiting
                                          ? 'جارٍ تحميل الغرفة…'
                                          : snapshot.hasError
                                          ? 'تعذر تحميل الغرفة'
                                          : 'لا توجد غرفة عامة متاحة'),
                                ),
                                trailing: room != null
                                    ? const Icon(Icons.chevron_left)
                                    : null,
                                onTap: room != null && title != null
                                    ? () => _openRoom(
                                        room.id,
                                        title,
                                        data?['seatCount'] as int?,
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            'أعضاء القبيلة',
                            style: TextStyle(
                              color: roomTribeInk,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        for (final uid in {
                          tribe.leaderUid,
                          ...tribe.memberUids,
                        }) ...[
                          _TribeMember(
                            key: ValueKey(uid),
                            uid: uid,
                            leader: uid == tribe.leaderUid,
                            showRole: true,
                          ),
                          const Divider(height: 1, color: roomTribeBorder),
                        ],
                        if (tribe.description.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(tribe.description),
                          ),
                        const SizedBox(height: 12),
                        TribeArmyPanel(
                          key: ValueKey(tribe.id),
                          tribeId: tribe.id,
                          isLeader: leader,
                          tribeName: tribe.name,
                          canEnterCity: leader || details.isMember,
                          snapshot: setup,
                        ),
                        if (leader) ...[
                          Card(
                            child: ExpansionTile(
                              leading: const Icon(Icons.person_add_outlined),
                              title: const Text('طلبات الانضمام'),
                              subtitle: Text(
                                '${localizations.formatDecimal(details.applicants.length)} طلب',
                              ),
                              children: [
                                for (final uid in details.applicants)
                                  _TribeMember(
                                    key: ValueKey(uid),
                                    uid: uid,
                                    trailing: Wrap(
                                      children: [
                                        IconButton(
                                          tooltip: 'قبول',
                                          onPressed: _saving
                                              ? null
                                              : () => _perform(
                                                  () => _service.decide(
                                                    tribe.id,
                                                    uid,
                                                    true,
                                                  ),
                                                ),
                                          icon: const Icon(Icons.check),
                                        ),
                                        IconButton(
                                          tooltip: 'رفض',
                                          onPressed: _saving
                                              ? null
                                              : () => _perform(
                                                  () => _service.decide(
                                                    tribe.id,
                                                    uid,
                                                    false,
                                                  ),
                                                ),
                                          icon: const Icon(Icons.close),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.settings_outlined),
                              title: const Text('إعدادات القبيلة'),
                              onTap: _saving
                                  ? null
                                  : () async {
                                      if (await showTribeEditor(
                                        context,
                                        tribe: tribe,
                                      ))
                                        _reload();
                                    },
                            ),
                          ),
                        ] else if (details.isMember)
                          OutlinedButton(
                            onPressed: _saving ? null : _leave,
                            child: const Text('مغادرة القبيلة'),
                          ),
                      ],
                    ),
                  ),
                  if (!leader &&
                      !details.isMember &&
                      (details.canJoin || details.pending))
                    SafeArea(
                      top: false,
                      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: RoomTribeAction(
                        label: details.pending ? 'طلبك قيد المراجعة' : 'انضمام',
                        gold: true,
                        onPressed: _saving || details.pending
                            ? null
                            : () => _perform(() => _service.join(tribe.id)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _TribeMember extends StatefulWidget {
  const _TribeMember({
    super.key,
    required this.uid,
    this.leader = false,
    this.showRole = false,
    this.trailing,
  });

  final String uid;
  final bool leader;
  final bool showRole;
  final Widget? trailing;

  @override
  State<_TribeMember> createState() => _TribeMemberState();
}

class _TribeMemberState extends State<_TribeMember> {
  late final _profile = FriendsService().loadPublicProfile(widget.uid);

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _profile,
    builder: (context, snapshot) {
      final profile = snapshot.data;
      final name = profile?['displayName'];
      final photo = profile?['photoUrl'];
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
        leading: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: roomTribeGold),
          ),
          child: RoomMemberAvatar(
            url: photo is String ? photo : null,
            radius: 21,
          ),
        ),
        title: Text(
          name is String && name.isNotEmpty ? name : 'عضو همس الخليج',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing:
            widget.trailing ??
            (widget.showRole
                ? RoomTribeRole(
                    widget.leader ? 'قائد القبيلة' : 'عضو',
                    highlight: widget.leader,
                  )
                : null),
      );
    },
  );
}
