// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

const royalProfileGold = Color(0xFFF1CD83);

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
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFF44171B), Color(0xFF22090D)],
      ),
      border: Border.all(color: const Color(0xFFA57444)),
      borderRadius: BorderRadius.circular(20),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: SizedBox(
                  height: 114,
                  width: double.infinity,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x790E0205)],
                      ),
                      border: Border(
                        bottom: BorderSide(color: royalProfileGold),
                      ),
                    ),
                    child: Image.asset(
                      'assets/rooms/popular/burgundy-majlis.webp',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -.25),
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              PositionedDirectional(bottom: 0, start: 14, child: avatar),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: identity,
                      ),
                    ),
                    if (room != null) ...[
                      const SizedBox(width: 8),
                      Flexible(flex: 4, child: room!),
                    ],
                  ],
                ),
                const SizedBox(height: 7),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF2F0E12),
                    border: Border.all(color: const Color(0xFFCF9E57)),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    child: ranks,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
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
      _showPosts ? widget.posts : widget.about,
      const SizedBox(height: 6),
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
          foregroundColor: royalProfileGold,
          selectedForegroundColor: const Color(0xFFFFEDDB),
          backgroundColor: const Color(0xFF3A0A17),
          selectedBackgroundColor: const Color(0xFF7D1B32),
          side: const BorderSide(color: Color(0xFFA9744C)),
        ),
      ),
    ],
  );
}

class RoyalProfileActions extends StatelessWidget {
  const RoyalProfileActions({super.key, required this.contact, this.onGift});

  final Widget contact;
  final VoidCallback? onGift;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF2A0711),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFCE1A9), Color(0xFFE9B86A), Color(0xFFD39C54)],
            ),
            border: Border.all(color: const Color(0xFFFFD991)),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            children: [
              if (onGift != null) ...[
                Expanded(
                  child: TextButton.icon(
                    onPressed: onGift,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF391B11),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    icon: const Icon(Icons.card_giftcard_rounded, size: 20),
                    label: const Text('إرسال هدية'),
                  ),
                ),
                const SizedBox(
                  height: 25,
                  child: VerticalDivider(width: 1, color: Color(0xFF6B4222)),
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
