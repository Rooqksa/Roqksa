// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const royalProfileGold = Color(0xFFF1CD83);
const pearlProfileBackground = Color(0xFFF5F2ED);
const pearlProfileInk = Color(0xFF3A3532);
const pearlProfileSage = Color(0xFFC5DED4);
const pearlProfileLavender = Color(0xFF73538F);

class PearlProfilePanel extends StatelessWidget {
  const PearlProfilePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.tint = const Color(0xFFFFFCFA),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color tint;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFF0E9E3)),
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
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    pearlProfileBackground,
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
          const Positioned(
            top: 17,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Icon(Icons.waves_rounded, color: Color(0xFF305B50), size: 30),
                Text(
                  'همس الخليج',
                  style: TextStyle(
                    color: Color(0xFF305B50),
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
                    tint: const Color(0xF8FFFCFA),
                    child: Row(
                      children: [
                        Expanded(child: identity),
                        const Icon(
                          Icons.park_outlined,
                          size: 25,
                          color: Color(0xFFAC8CBE),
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
      Padding(padding: const EdgeInsets.fromLTRB(14, 1, 14, 10), child: ranks),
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
          foregroundColor: pearlProfileInk,
          selectedForegroundColor: const Color(0xFF275447),
          backgroundColor: const Color(0xFFF3EEEA),
          selectedBackgroundColor: pearlProfileSage,
          side: const BorderSide(color: Color(0xFFE9E1DC)),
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
    color: pearlProfileBackground,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFD9E9E1), pearlProfileSage],
            ),
            border: Border.all(color: const Color(0xFFB4D0C4)),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            children: [
              if (onGift != null) ...[
                Expanded(
                  child: TextButton.icon(
                    onPressed: onGift,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF254A40),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    icon: const Icon(Icons.card_giftcard_rounded, size: 20),
                    label: const Text('إرسال هدية'),
                  ),
                ),
                const SizedBox(
                  height: 25,
                  child: VerticalDivider(width: 1, color: Color(0xFF9BBCAE)),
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
    color: const Color(0xFF421719),
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: Color(0xFFAE7852)),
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
                Icon(icon, color: royalProfileGold, size: 16),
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
                  const Icon(
                    Icons.chevron_left,
                    color: royalProfileGold,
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
