// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'royal_public_profile.dart';
import 'roqksa_palette.dart';

class PearlProfileDetails extends StatelessWidget {
  const PearlProfileDetails({
    super.key,
    required this.about,
    required this.posts,
    required this.relationship,
    required this.achievements,
    required this.gifts,
    this.level,
    this.room,
    this.roomTools,
    this.onOpenAchievements,
    this.onOpenRoom,
  });

  final Widget about, posts, relationship, achievements, gifts;
  final int? level;
  final String? room;
  final Widget? roomTools;
  final VoidCallback? onOpenAchievements, onOpenRoom;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 78,
                child: PearlProfilePanel(
                  padding: const EdgeInsets.fromLTRB(5, 11, 5, 11),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.workspace_premium_outlined,
                        color: Color(0xFF94753D),
                        size: 23,
                      ),
                      const Text('المستوى', style: TextStyle(fontSize: 12)),
                      const SizedBox(height: 4),
                      Container(
                        width: 51,
                        constraints: const BoxConstraints(minHeight: 51),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: RoqksaPalette.of(context).line),
                          color: RoqksaPalette.of(context).field,
                        ),
                        child: Text(
                          level?.toString() ?? '—',
                          style: TextStyle(
                            color: RoqksaPalette.of(context).ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Divider(color: RoqksaPalette.of(context).line, height: 1),
                      const SizedBox(height: 8),
                      const Text(
                        'الإنجازات',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                      achievements,
                      if (onOpenAchievements != null)
                        IconButton(
                          onPressed: onOpenAchievements,
                          tooltip: 'عرض الشارات والألقاب',
                          color: RoqksaPalette.of(context).accent,
                          icon: const Icon(Icons.military_tech_outlined),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PearlProfilePanel(
                      padding: const EdgeInsets.all(8),
                      child: RoyalProfileTabs(about: about, posts: posts),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _miniCard(
                            context,
                            'العلاقات',
                            Icons.favorite_outline,
                            relationship,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _miniCard(
                            context,
                            'الداعمون',
                            Icons.group_outlined,
                            const Text(
                              'لا توجد بيانات للعرض',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 10),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: RoqksaPalette.of(context).panel,
                      borderRadius: BorderRadius.circular(19),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onOpenRoom,
                        child: Stack(
                          fit: StackFit.passthrough,
                          children: [
                            Positioned.fill(
                              child: Image.asset(
                                'assets/profile/pearl-majlis.webp',
                                fit: BoxFit.cover,
                                alignment: Alignment.centerLeft,
                                excludeFromSemantics: true,
                              ),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerRight,
                                  end: Alignment.centerLeft,
                                  colors: [
                                    RoqksaPalette.of(context).panel,
                                    RoqksaPalette.of(context)
                                        .panel
                                        .withValues(alpha: .93),
                                    RoqksaPalette.of(context)
                                        .panel
                                        .withValues(alpha: .21),
                                  ],
                                  stops: [0, .32, 1],
                                ),
                              ),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 74),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    11,
                                    10,
                                    11,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.mic_none_rounded,
                                            size: 17,
                                            color: RoqksaPalette.of(context)
                                                .accent,
                                          ),
                                          SizedBox(width: 3),
                                          Text(
                                            'الغرف',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        room ?? 'لا توجد غرفة معروضة',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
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
            ],
          ),
          if (roomTools != null) ...[const SizedBox(height: 8), roomTools!],
          const SizedBox(height: 10),
          gifts,
        ],
      );

  Widget _miniCard(
          BuildContext context, String title, IconData icon, Widget child) =>
      PearlProfilePanel(
        padding: const EdgeInsets.fromLTRB(4, 7, 4, 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: RoqksaPalette.of(context).accent),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child,
            ],
          ),
        ),
      );
}
