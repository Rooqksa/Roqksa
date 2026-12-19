// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'room_member_avatar.dart';
import 'roqksa_palette.dart';
import 'profile_photo_view.dart';
import 'vip_avatar_frame.dart';

class AccountCard extends StatelessWidget {
  const AccountCard({
    super.key,
    required this.details,
    this.photo,
    this.photoUid,
    this.vipFrameLevel,
    this.vipFrameDesign,
  });

  final Widget details;
  final String? photo;
  final String? photoUid;
  final int? vipFrameLevel, vipFrameDesign;

  @override
  Widget build(BuildContext context) {
    final palette = RoqksaPalette.of(context);
    final radius = BorderRadius.circular(22);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: palette.line),
        gradient: LinearGradient(
          colors: [palette.background, palette.panel, palette.field],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final avatarSize = math.min(constraints.maxWidth * .39, 158.0);
            final fallback = RoomMemberAvatar.hasPhoto(photo)
                ? Image.network(
                    photo!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _placeholder(palette, avatarSize),
                  )
                : _placeholder(palette, avatarSize);
            final uid = photoUid;
            final portrait = uid == null
                ? fallback
                : ProfilePhotoView(key: ValueKey(uid), uid: uid, fallback: fallback);
            return Row(
              textDirection: TextDirection.rtl,
              children: [
                if (vipFrameDesign case final design?)
                  VipAvatarFramePreview(frame: design, size: avatarSize, portrait: portrait)
                else if (vipFrameLevel case final level?)
                  VipAvatarFrame(
                    level: level,
                    size: avatarSize,
                    portrait: portrait,
                  )
                else
                  SizedBox.square(
                    dimension: avatarSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            palette.accent.withValues(alpha: .22),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(avatarSize * .14),
                        child: ClipOval(child: portrait),
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(child: details),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _placeholder(RoqksaPalette palette, double size) => Icon(
    Icons.person_outline_rounded,
    color: palette.muted,
    size: size * .53,
  );
}
