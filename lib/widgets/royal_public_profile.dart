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
    this.bio,
  });

  final Widget avatar;
  final Widget identity;
  final Widget ranks;
  final Widget? room;
  final String? bio;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFF64142B), Color(0xFF300814)],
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
                padding: const EdgeInsets.only(bottom: 33),
                child: SizedBox(
                  height: 155,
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
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                if (bio case final value? when value.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.start,
                  ),
                ],
                const SizedBox(height: 10),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF48101D),
                    border: Border.all(color: const Color(0xFFCF9E57)),
                    borderRadius: BorderRadius.circular(10),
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
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('نبذة')),
          ButtonSegment(value: true, label: Text('المنشورات')),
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
    color: const Color(0xFF2A0711),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
        child: Row(
          children: [
            Expanded(child: contact),
            if (onGift != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onGift,
                  style: FilledButton.styleFrom(
                    backgroundColor: royalProfileGold,
                    foregroundColor: const Color(0xFF3D1510),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.card_giftcard_rounded, size: 19),
                  label: const Text('إرسال هدية'),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
