// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import '../widgets/official_rank_art.dart';
import 'package:flutter/services.dart';

import '../services/vip_service.dart';

import 'member_name.dart';
import 'neon_three.dart' as neon;
import 'vip_avatar_frame.dart';
import 'vip_color.dart';
import 'profile_reference_panel.dart';
import 'room_member_avatar.dart';
import 'profile_photo_view.dart';
import 'premium_id_catalog.dart';
import 'royal_public_profile.dart';
import 'roqksa_palette.dart';

class ProfileIdentity extends StatelessWidget {
  const ProfileIdentity({
    super.key,
    required this.design,
    required this.name,
    this.id,
    this.photo,
    this.photoUid,
    this.role,
    this.vip,
    this.level,
    this.vipFrameLevel,
    this.vipFrameDesign,
    this.vipIdColor,
    this.vipBadgeColor,
    this.nameColor,
    this.royalCover = false,
    this.neonProfile = false,
    this.country,
    this.room,
    this.tribe,
  });

  final int design;
  final String name;
  final String? id, photo, role;
  final String? photoUid;
  final int? vip, level;
  final int? vipFrameLevel, vipFrameDesign;
  final Color? vipIdColor;
  final Color? vipBadgeColor;
  final Object? nameColor;
  final bool royalCover, neonProfile;
  final String? country;
  final Widget? room, tribe;

  static const gold = Color(0xFFF3CD8E);

  @override
  Widget build(BuildContext context) {
    final royal = design == 2;
    final official = design == 6;
    final soft = design == 4;
    final palette = RoqksaPalette.of(context);
    final accent = palette.accent;
    final size = royalCover
        ? 112.0
        : royal
            ? 100.0
            : official
                ? 76.0
                : 82.0;
    final fallback = RoomMemberAvatar.hasPhoto(photo)
        ? Image.network(
            photo!,
            fit: BoxFit.cover,
            errorBuilder: (_, error, stack) => const _PortraitFallback(),
          )
        : const _PortraitFallback();
    final uid = photoUid;
    final portrait = ColoredBox(
      color: palette.panel,
      child: uid == null
          ? fallback
          : ProfilePhotoView(key: ValueKey(uid), uid: uid, fallback: fallback),
    );
    final silhouette = ClipRRect(
      borderRadius: soft
          ? const BorderRadius.vertical(
              top: Radius.circular(70),
              bottom: Radius.circular(10),
            )
          : BorderRadius.circular(design == 3 ? 17 : 80),
      child: SizedBox.square(dimension: size, child: portrait),
    );
    final frameLevel = vipFrameLevel;
    final frame = vipFrameDesign;
    final circularPortrait = ClipOval(
      key: const ValueKey('pearl-profile-avatar'),
      child: SizedBox.square(dimension: size, child: portrait),
    );
    final avatar = royalCover && frame == null && frameLevel == null
        ? DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.panel,
              border: Border.all(color: palette.line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x261C2926),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: circularPortrait,
            ),
          )
        : frame != null
            ? VipAvatarFramePreview(
                frame: frame,
                size: size + 6,
                portrait: royalCover ? circularPortrait : portrait,
              )
            : frameLevel == null
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: accent,
                        width: official || royal ? 2 : 1.2,
                      ),
                      borderRadius: soft
                          ? const BorderRadius.vertical(
                              top: Radius.circular(70),
                              bottom: Radius.circular(10),
                            )
                          : BorderRadius.circular(design == 3 ? 18 : 80),
                    ),
                    child: Padding(
                        padding: const EdgeInsets.all(3), child: silhouette),
                  )
                : VipAvatarFrame(
                    level: frameLevel,
                    size: size + 6,
                    portrait: royalCover ? circularPortrait : portrait,
                  );
    final rank = vip;
    final vipBadge =
        rank != null && rank >= 1 && rank <= VipService.defaultColors.length
            ? VipRankBadge(
                level: rank,
                color: vipBadgeColor ??
                    Color(0xFF000000 | VipService.defaultColors[rank - 1]),
              )
            : official
                ? _Label(
                    icon: Icons.emoji_events_rounded,
                    text: 'VIP —',
                    color: accent.withValues(alpha: .7),
                    direction: TextDirection.ltr,
                  )
                : null;
    final regularId = switch (id) {
      final String publicId => Semantics(
          button: true,
          label: 'نسخ معرّف العضو',
          child: InkWell(
            onTap: () => Clipboard.setData(ClipboardData(text: publicId)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                royalCover ? 'المعرّف: $publicId' : 'ID $publicId',
                textDirection:
                    royalCover ? TextDirection.rtl : TextDirection.ltr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: accent, fontSize: 13),
              ),
            ),
          ),
        ),
      null => const SizedBox.shrink(),
    };
    if (neonProfile) {
      return Column(children: [
        neon.NeonPortrait(frame == null && frameLevel == null ? portrait : avatar),
        const SizedBox(height: 10),
        if (rank != null && rank > 0) RankName(rank, name, size: 26) else MemberName(name, appearance: nameColor, maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        if (id != null)
          neon.NeonPanel(uid == null ? regularId : PremiumIdLabel(
            key: ValueKey(uid), uid: uid, fallback: regularId, vipColor: vipIdColor)),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (level != null) Chip(avatar: const Icon(Icons.stars, color: Color(0xff7bf9ac)),
            backgroundColor: const Color(0xff123f33), label: Text('$level', style: const TextStyle(color: Colors.white))),
          if (rank != null && rank > 0 && vipBadge != null) vipBadge,
          if (country?.isNotEmpty == true) Chip(backgroundColor: const Color(0xff152833),
            label: Text(country!, style: const TextStyle(color: Colors.white))),
          if (role != null) Text(role!, style: const TextStyle(color: neon.cyan)),
          if (tribe != null) tribe!,
        ]),
      ]);
    }
    final identity = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: royalCover
          ? CrossAxisAlignment.start
          : royal
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
      children: [
        if (rank != null && rank > 0) RankName(rank, name, size: 24) else MemberName(
          name,
          appearance: nameColor,
          maxLines: royalCover ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.ink,
            fontSize: royal ? 33 : (official ? 26 : 24),
            fontWeight: FontWeight.w800,
          ),
        ),
        if (photoUid case final uid?)
          PremiumIdLabel(
            key: ValueKey(uid),
            uid: uid,
            fallback: regularId,
            vipColor: vipIdColor,
          )
        else
          regularId,
        if (role != null && !royalCover)
          Text(role!, style: TextStyle(color: accent, fontSize: 12)),
        if (official && !royalCover && vipBadge != null) ...[
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: vipBadge,
          ),
        ],
      ],
    );
    final levelLabel = _Label(
      icon: Icons.bar_chart_rounded,
      color: accent,
      text: level == null ? 'مستوى الحساب —' : 'مستوى الحساب $level',
    );

    if (royalCover) {
      return RoyalProfileHeader(
        key: const ValueKey('royal-profile-header'),
        avatar: avatar,
        identity: identity,
        room: room,
        ranks: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (rank != null && rank > 0 && vipBadge != null) vipBadge,
            if (role case final name? when name.isNotEmpty)
              Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            if (tribe != null) tribe!,
          ],
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.panel,
        gradient: LinearGradient(
          colors: [palette.selected, palette.panel],
        ),
        borderRadius: BorderRadius.circular(official ? 17 : 20),
        border: Border.all(
          color: official
              ? const Color(0xFFC59865)
              : accent.withValues(alpha: .65),
        ),
        image: royal
            ? const DecorationImage(
                image: AssetImage('assets/profile/burgundy-satin.webp'),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: official ? 10 : 14,
          vertical: 14,
        ),
        child: royal
            ? Column(
                children: [
                  Icon(Icons.workspace_premium_rounded, color: accent),
                  const SizedBox(height: 4),
                  avatar,
                  const SizedBox(height: 8),
                  identity,
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [if (vipBadge != null) vipBadge, levelLabel],
                  ),
                ],
              )
            : Column(
                children: [
                  Row(
                    children: [
                      avatar,
                      const SizedBox(width: 10),
                      Expanded(child: identity),
                      if (official) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 1,
                          height: 58,
                          color: accent.withValues(alpha: .26),
                        ),
                        const SizedBox(width: 8),
                        _LevelShield(level: level),
                      ],
                    ],
                  ),
                  if (!official) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [if (vipBadge != null) vipBadge, levelLabel],
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _LevelShield extends StatelessWidget {
  const _LevelShield({required this.level});

  final int? level;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 98,
        height: 76,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.asset(
              'assets/profile/level-shield.webp',
              width: 98,
              height: 76,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'مستوى الحساب',
                    style: TextStyle(
                      color: ProfileReferencePanel.cream,
                      fontSize: 9,
                    ),
                  ),
                  SizedBox(
                    width: 58,
                    height: 27,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        level?.toString() ?? '—',
                        style: const TextStyle(
                          color: ProfileReferencePanel.gold,
                          fontSize: 23,
                          height: 1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _PortraitFallback extends StatelessWidget {
  const _PortraitFallback();

  @override
  Widget build(BuildContext context) =>
      const Icon(Icons.person_rounded, color: ProfileIdentity.gold, size: 33);
}

class _Label extends StatelessWidget {
  const _Label({
    required this.text,
    required this.icon,
    required this.color,
    this.direction,
  });

  final String text;
  final IconData icon;
  final Color color;
  final TextDirection? direction;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: ShapeDecoration(
          color: RoqksaPalette.of(context).panel,
          shape: StadiumBorder(
            side: BorderSide(color: color.withValues(alpha: .66)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 15),
              const SizedBox(width: 4),
              Text(
                text,
                textDirection: direction,
                style: TextStyle(color: color, fontSize: 12),
              ),
            ],
          ),
        ),
      );
}
