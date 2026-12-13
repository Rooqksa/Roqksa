// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

const roomTribeInk = Color(0xFFFFE8CB);
const roomTribeGold = Color(0xFFFFD586);
const roomTribeBorder = Color(0xFF874536);
const roomTribeSurface = Color(0xFF310C12);
const roomTribeBackground = LinearGradient(
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
  colors: [Color(0xFF3A0D15), Color(0xFF1A0607), Color(0xFF120404)],
);

class RoomTribeShield extends StatelessWidget {
  const RoomTribeShield({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/tribes/profile-room-shield.webp',
    width: size,
    height: size,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

class RoomTribeRole extends StatelessWidget {
  const RoomTribeRole(this.label, {super.key, this.highlight = false});
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: highlight ? const Color(0xFF69151A) : const Color(0xFF3A2117),
      border: Border.all(color: const Color(0xFFCC984B)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: roomTribeGold, fontSize: 10),
      ),
    ),
  );
}

class RoomTribeAction extends StatelessWidget {
  const RoomTribeAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.gold = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool gold;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(13),
      gradient: gold && onPressed != null
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF4BE5D), Color(0xFFFFDD87), Color(0xFFAD6E26)],
            )
          : null,
      color: const Color(0xFF310B10),
    ),
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        foregroundColor: gold ? const Color(0xFF361004) : roomTribeInk,
        disabledForegroundColor: roomTribeInk.withValues(alpha: .65),
        side: const BorderSide(color: roomTribeGold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}
