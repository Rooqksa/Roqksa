// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'room_member_avatar.dart';

class ProfileIdentity extends StatelessWidget {
  const ProfileIdentity({
    super.key,
    required this.design,
    required this.name,
    this.id,
    this.photo,
    this.role,
    this.vip,
    this.level,
  });

  final int design;
  final String name;
  final String? id, photo, role;
  final int? vip, level;

  static const gold = Color(0xFFF3CD8E);

  @override
  Widget build(BuildContext context) {
    final royal = design == 2;
    final compact = design == 6;
    final soft = design == 4;
    final accent = soft ? const Color(0xFFFFB7AC) : gold;
    final silhouette = ClipRRect(
      borderRadius: soft
          ? const BorderRadius.vertical(
              top: Radius.circular(70),
              bottom: Radius.circular(10),
            )
          : BorderRadius.circular(design == 3 ? 17 : 80),
      child: SizedBox.square(
        dimension: royal
            ? 100
            : compact
            ? 62
            : 82,
        child: ColoredBox(
          color: const Color(0xFF591B29),
          child: RoomMemberAvatar.hasPhoto(photo)
              ? Image.network(
                  photo!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, stack) => const _PortraitFallback(),
                )
              : const _PortraitFallback(),
        ),
      ),
    );
    final avatar = DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: accent, width: royal ? 2 : 1.2),
        borderRadius: soft
            ? const BorderRadius.vertical(
                top: Radius.circular(70),
                bottom: Radius.circular(10),
              )
            : BorderRadius.circular(design == 3 ? 18 : 80),
      ),
      child: Padding(padding: const EdgeInsets.all(3), child: silhouette),
    );
    final vipBadge = vip == null
        ? null
        : _Label(
            icon: Icons.workspace_premium_rounded,
            text: 'VIP $vip',
            color: accent,
            direction: TextDirection.ltr,
          );
    final identity = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: royal
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: const Color(0xFFFFEDD7),
            fontSize: royal ? 33 : 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (id case final String publicId)
          Semantics(
            button: true,
            label: 'نسخ معرّف العضو',
            child: InkWell(
              onTap: () => Clipboard.setData(ClipboardData(text: publicId)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'ID $publicId',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: accent, fontSize: 13),
                ),
              ),
            ),
          ),
        if (role != null)
          Text(role!, style: TextStyle(color: accent, fontSize: 12)),
        if (compact && vipBadge != null) ...[
          const SizedBox(height: 4),
          vipBadge,
        ],
      ],
    );
    final levelLabel = _Label(
      icon: Icons.bar_chart_rounded,
      color: accent,
      text: level == null ? 'مستوى الحساب —' : 'مستوى الحساب $level',
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF3A0E19),
        gradient: LinearGradient(
          colors: switch (design) {
            2 => const [Color(0xFF731027), Color(0xFF29050D)],
            3 => const [Color(0xFF300C19), Color(0xFF14070D)],
            4 => const [Color(0xFF633445), Color(0xFF2D1220)],
            _ => const [Color(0xFF5C1024), Color(0xFF300711)],
          },
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: .65)),
        image: royal
            ? const DecorationImage(
                image: AssetImage('assets/profile/burgundy-satin.webp'),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                      if (compact) ...[
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 69,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                size: 20,
                                color: accent,
                              ),
                              Text(
                                level?.toString() ?? '—',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'مستوى الحساب',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: accent, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (!compact) ...[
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
      color: const Color(0xFF3A1019),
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
