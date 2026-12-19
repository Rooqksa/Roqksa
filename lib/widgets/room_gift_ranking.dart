// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/room_gift_service.dart';
import '../services/vip_service.dart';
import 'room_member_avatar.dart';

class RoomGiftRanking extends StatefulWidget {
  const RoomGiftRanking({
    super.key,
    required this.service,
    required this.received,
    required this.onOpenMember,
  });

  final RoomGiftService? service;
  final bool received;
  final void Function(String uid, String name, String? photo) onOpenMember;

  @override
  State<RoomGiftRanking> createState() => _RoomGiftRankingState();
}

class _RoomGiftRankingState extends State<RoomGiftRanking>
    with AutomaticKeepAliveClientMixin {
  static const _gold = Color(0xFFFFD2A2);
  RoomGiftPeriod _period = RoomGiftPeriod.week;
  bool _previousWeek = false;
  late var _ranking = _load();
  final _profiles = <String, Future<Map<String, dynamic>?>>{};

  @override
  bool get wantKeepAlive => true;

  Future<List<RoomGiftRank>> _load() =>
      widget.service?.rank(
        _period,
        received: widget.received,
        previousWeek: _previousWeek,
      ) ??
      Future.value(const []);

  void _reload() => setState(() => _ranking = _load());

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 5,
            children: [
              for (final period in RoomGiftPeriod.values)
                ChoiceChip(
                  label: Text(period.label),
                  selected: _period == period,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _period = period;
                      _previousWeek = false;
                      _ranking = _load();
                    });
                  },
                ),
            ],
          ),
        ),
        if (_period == RoomGiftPeriod.week)
          Wrap(
            spacing: 6,
            children: [
              for (final previous in [false, true])
                ChoiceChip(
                  label: Text(previous ? 'الأسبوع الماضي' : 'هذا الأسبوع'),
                  selected: _previousWeek == previous,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _previousWeek = previous;
                      _ranking = _load();
                    });
                  },
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 15, end: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.received
                      ? 'الهدايا الرمزية المستلَمة'
                      : 'الهدايا الرمزية المرسَلة',
                  style: const TextStyle(color: _gold),
                ),
              ),
              IconButton(
                tooltip: 'تحديث الترتيب',
                onPressed: _reload,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<RoomGiftRank>>(
            future: _ranking,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: _reload,
                    child: const Text('تعذر تحميل الترتيب. أعد المحاولة.'),
                  ),
                );
              }
              final ranks = snapshot.data ?? const [];
              if (ranks.isEmpty)
                return const Center(
                  child: Text('لا توجد هدايا في هذه الفترة.'),
                );
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                itemCount: ranks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, index) =>
                    _rankRow(ranks[index], index + 1),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _rankRow(RoomGiftRank rank, int place) =>
      FutureBuilder<Map<String, dynamic>?>(
        future: _profiles.putIfAbsent(
          rank.uid,
          () => FriendsService()
              .loadPublicProfile(rank.uid)
              .catchError((Object _) => null),
        ),
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final name = profile?['displayName'] as String? ?? 'عضو همس الخليج';
          final photo = profile?['photoUrl'] as String?;
          final vip = VipService.officialLevelOf(profile) ?? VipService.manualLevelOf(profile);
          return ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: place <= 3
                    ? const Color(0xFF996745)
                    : const Color(0xFF4C382C),
              ),
            ),
            tileColor: const Color(0xFF30231B),
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '$place',
                    style: const TextStyle(
                      color: _gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                RoomMemberAvatar(radius: 19, url: photo),
              ],
            ),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: vip > 0
                ? Text('VIP $vip', style: const TextStyle(color: _gold))
                : null,
            trailing: Text(
              '${rank.count}',
              style: const TextStyle(color: _gold, fontWeight: FontWeight.bold),
            ),
            onTap: () => widget.onOpenMember(rank.uid, name, photo),
          );
        },
      );
}
