// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'roqksa_palette.dart';

class PearlProfilePanel extends StatelessWidget {
  const PearlProfilePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: RoqksaPalette.of(context).panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: RoqksaPalette.of(context).line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x111F302A),
              offset: Offset(0, 4),
              blurRadius: 14,
            ),
          ],
        ),
        child: Padding(padding: padding, child: child),
      );
}

class RoyalProfileHeader extends StatelessWidget {
  const RoyalProfileHeader({
    super.key,
    required this.avatar,
    required this.identity,
    required this.ranks,
    this.room,
  });

  final Widget avatar;
  final Widget identity;
  final Widget ranks;
  final Widget? room;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 225,
                width: double.infinity,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        RoqksaPalette.of(context).background,
                      ],
                      stops: [0, .62, 1],
                    ),
                  ),
                  child: Image.asset(
                    'assets/profile/pearl-coast.webp',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              Positioned(
                top: 17,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    Icon(Icons.waves_rounded,
                        color: RoqksaPalette.of(context).accent, size: 30),
                    Text(
                      'همس الخليج',
                      style: TextStyle(
                        color: RoqksaPalette.of(context).accent,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              PositionedDirectional(
                start: 12,
                end: 12,
                bottom: 3,
                child: Row(
                  children: [
                    avatar,
                    const SizedBox(width: 10),
                    Expanded(
                      child: PearlProfilePanel(
                        child: Row(
                          children: [
                            Expanded(child: identity),
                            Icon(
                              Icons.park_outlined,
                              size: 25,
                              color: RoqksaPalette.of(context).accent,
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
          Padding(
              padding: const EdgeInsets.fromLTRB(14, 1, 14, 10), child: ranks),
          if (room != null) room!,
        ],
      );
}

class RoyalProfileTabs extends StatefulWidget {
  const RoyalProfileTabs({super.key, required this.about, required this.posts});

  final Widget about;
  final Widget posts;

  @override
  State<RoyalProfileTabs> createState() => _RoyalProfileTabsState();
}

class _RoyalProfileTabsState extends State<RoyalProfileTabs> {
  bool _showPosts = false;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('نبذة'),
                icon: Icon(Icons.person_rounded, size: 16),
              ),
              ButtonSegment(
                value: true,
                label: Text('المنشورات'),
                icon: Icon(Icons.image_outlined, size: 16),
              ),
            ],
            selected: {_showPosts},
            onSelectionChanged: (value) =>
                setState(() => _showPosts = value.single),
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              foregroundColor: RoqksaPalette.of(context).ink,
              selectedForegroundColor: RoqksaPalette.of(context).ink,
              backgroundColor: RoqksaPalette.of(context).panel,
              selectedBackgroundColor: RoqksaPalette.of(context).selected,
              side: BorderSide(color: RoqksaPalette.of(context).line),
            ),
          ),
          const SizedBox(height: 7),
          _showPosts ? widget.posts : widget.about,
        ],
      );
}

class RoyalProfileActions extends StatelessWidget {
  const RoyalProfileActions({super.key, required this.contact, this.onGift});

  final Widget contact;
  final VoidCallback? onGift;

  @override
  Widget build(BuildContext context) => Material(
        color: RoqksaPalette.of(context).chrome,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    RoqksaPalette.of(context).panel,
                    RoqksaPalette.of(context).selected
                  ],
                ),
                border: Border.all(color: RoqksaPalette.of(context).line),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                children: [
                  if (onGift != null) ...[
                    Expanded(
                      child: TextButton.icon(
                        onPressed: onGift,
                        style: TextButton.styleFrom(
                          foregroundColor: RoqksaPalette.of(context).accent,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          textStyle:
                              const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        icon: const Icon(Icons.card_giftcard_rounded, size: 20),
                        label: const Text('إرسال هدية'),
                      ),
                    ),
                    SizedBox(
                      height: 25,
                      child: VerticalDivider(
                          width: 1, color: RoqksaPalette.of(context).line),
                    ),
                  ],
                  Expanded(child: contact),
                ],
              ),
            ),
          ),
        ),
      );
}

class RoyalProfileCollectionCard extends StatelessWidget {
  const RoyalProfileCollectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.onOpen,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Material(
        color: RoqksaPalette.of(context).panel,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: RoqksaPalette.of(context).line),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 7, 7, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon,
                        color: RoqksaPalette.of(context).accent, size: 16),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (onOpen != null)
                      Icon(
                        Icons.chevron_left,
                        color: RoqksaPalette.of(context).accent,
                        size: 15,
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                SizedBox(height: 42, child: Center(child: child)),
              ],
            ),
          ),
        ),
      );
}
