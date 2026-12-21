// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/profile_visit_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/room_tracking_panel.dart';
import 'public_profile_screen.dart';

const _gold = Color(0xFFE7BB67);
const _goldBorder = Color(0xFFB68045);

class ProfileVisitorsScreen extends StatefulWidget {
  const ProfileVisitorsScreen({super.key, this.onJoinRoom});

  final JoinTrackedRoom? onJoinRoom;

  @override
  State<ProfileVisitorsScreen> createState() => _ProfileVisitorsScreenState();
}

class _ProfileVisitorsScreenState extends State<ProfileVisitorsScreen> {
  late final _visitors = ProfileVisitService().watchMyVisitors();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Theme(
      data: BurgundyTheme.of(context),
      child: Scaffold(
        appBar: AppBar(
          centerTitle: true,
          title: const Text(
            'من زار ملفي',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
          ),
          foregroundColor: BurgundyTheme.ink,
          flexibleSpace: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color(0xFF3D0816),
                  Color(0xFF5D1125),
                  Color(0xFF390913),
                ],
              ),
              border: Border(bottom: BorderSide(color: _goldBorder)),
            ),
          ),
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF24070E), Color(0xFF390C19)],
            ),
          ),
          child: FirebaseAuth.instance.currentUser == null
              ? const Center(child: Text('سجّل الدخول لعرض زوار ملفك.'))
              : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _visitors,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(child: Text('تعذر تحميل الزيارات.'));
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: _gold),
                      );
                    }
                    final visitors = snapshot.data?.docs ?? [];
                    if (visitors.isEmpty) {
                      return const Center(
                        child: Text('لا توجد زيارات حتى الآن.'),
                      );
                    }
                    return SafeArea(
                      top: false,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
                        itemCount: visitors.length,
                        findItemIndexCallback: (key) {
                          final index = visitors.indexWhere(
                            (visit) => ValueKey(visit.id) == key,
                          );
                          return index < 0 ? null : index;
                        },
                        separatorBuilder: (_, index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final document = visitors[index];
                          final visit = document.data();
                          final lastVisit = visit['lastVisitedAt'];
                          final count = visit['visitCount'];
                          return _VisitorCard(
                            key: ValueKey(document.id),
                            visitorId: document.id,
                            onJoinRoom: widget.onJoinRoom,
                            lastVisit: lastVisit is Timestamp
                                ? lastVisit.toDate()
                                : null,
                            visitCount: count is int && count > 0
                                ? count
                                : null,
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ),
    ),
  );
}

class _VisitorCard extends StatefulWidget {
  const _VisitorCard({
    super.key,
    required this.visitorId,
    required this.onJoinRoom,
    required this.lastVisit,
    required this.visitCount,
  });

  final String visitorId;
  final JoinTrackedRoom? onJoinRoom;
  final DateTime? lastVisit;
  final int? visitCount;

  @override
  State<_VisitorCard> createState() => _VisitorCardState();
}

class _VisitorCardState extends State<_VisitorCard> {
  late final _profile = FirebaseFirestore.instance
      .collection('publicProfiles')
      .doc(widget.visitorId)
      .get();

  String _lastVisit(BuildContext context) {
    final visit = widget.lastVisit?.toLocal();
    if (visit == null) return 'آخر زيارة غير متاحة';
    final today = DateUtils.dateOnly(DateTime.now());
    if (DateUtils.isSameDay(today, visit)) return 'آخر زيارة اليوم';
    if (DateUtils.isSameDay(DateUtils.addDaysToDate(today, -1), visit)) {
      return 'آخر زيارة أمس';
    }
    if (DateUtils.isSameDay(DateUtils.addDaysToDate(today, -2), visit)) {
      return 'آخر زيارة قبل يومين';
    }
    final date = MaterialLocalizations.of(context).formatShortDate(visit);
    return 'آخر زيارة $date';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _profile,
    builder: (context, snapshot) {
      final profile = snapshot.data?.data();
      final displayName = profile?['displayName'];
      final name = displayName is String && displayName.trim().isNotEmpty
          ? displayName.trim()
          : 'عضو همس الخليج';
      final photo = profile?['photoUrl'];
      final visits = widget.visitCount;
      final counter = visits == null
          ? '—'
          : visits
                .toString()
                .split('')
                .map((digit) => '٠١٢٣٤٥٦٧٨٩'[int.parse(digit)])
                .join();
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF421322), Color(0xFF2B0A14)],
          ),
          border: Border.all(color: _goldBorder),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () => Navigator.of(context).push<void>(
              ThemedPageRoute(page: 'PublicProfileScreen',
                builder: (_) => PublicProfileScreen(
                  userId: widget.visitorId,
                  fallbackName: name,
                  fallbackPhoto: photo is String ? photo : null,
                  onJoinRoom: widget.onJoinRoom,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: _gold,
                    child: CircleAvatar(
                      radius: 24.5,
                      backgroundColor: const Color(0xFF542235),
                      foregroundColor: _gold,
                      foregroundImage: photo is String && photo.isNotEmpty
                          ? NetworkImage(photo)
                          : null,
                      child: const Icon(Icons.person_outline, size: 25),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: BurgundyTheme.ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _lastVisit(context),
                          style: const TextStyle(
                            color: Color(0xFFECCEC2),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 1,
                    height: 42,
                    color: _goldBorder,
                    margin: const EdgeInsetsDirectional.only(end: 8),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 44, maxWidth: 92),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          counter,
                          textAlign: TextAlign.center,
                          semanticsLabel: visits == null ? 'العدد غير مسجّل' : null,
                          style: const TextStyle(
                            color: _gold,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          visits == 1
                              ? 'زيارة'
                              : visits != null && visits >= 3 && visits <= 10
                              ? 'زيارات'
                              : 'زيارة',
                          style: const TextStyle(
                            color: BurgundyTheme.ink,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
