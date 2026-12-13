// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

const royalCarromGold = Color(0xFFFFD779);
const royalCarromInk = Color(0xFFF7F1FB);
const royalCarromBackground = Color(0xFF120D24);

class RoyalCarromTitle extends StatelessWidget {
  const RoyalCarromTitle({super.key});

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 13),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF281C46), Color(0xFF1D1435)],
          ),
          border: Border.all(color: royalCarromGold),
          borderRadius: BorderRadius.circular(17),
        ),
        child: const Row(
          children: [
            Expanded(
              child: Divider(color: royalCarromGold, indent: 10, endIndent: 10),
            ),
            Text(
              'كيرم ملكي',
              style: TextStyle(
                color: royalCarromGold,
                fontSize: 29,
                fontWeight: FontWeight.w900,
              ),
            ),
            Expanded(
              child: Divider(color: royalCarromGold, indent: 10, endIndent: 10),
            ),
          ],
        ),
      ),
      const SizedBox(
        width: 36,
        height: 22,
        child: CustomPaint(painter: _RoyalCrown()),
      ),
    ],
  );
}

class _RoyalCrown extends CustomPainter {
  const _RoyalCrown();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 36, size.height / 22);
    final gold = Paint()..color = royalCarromGold;
    final path = Path()
      ..moveTo(2, 7)
      ..lineTo(7, 18)
      ..lineTo(29, 18)
      ..lineTo(34, 7)
      ..lineTo(24, 13)
      ..lineTo(18, 2)
      ..lineTo(12, 13)
      ..close();
    canvas.drawPath(path, gold);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 19, 22, 2),
        const Radius.circular(1),
      ),
      gold,
    );
    for (final tip in const [Offset(2, 7), Offset(18, 2), Offset(34, 7)]) {
      canvas.drawCircle(tip, 1.8, gold);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RoyalCrown oldDelegate) => false;
}

class RoyalCarromModes extends StatelessWidget {
  const RoyalCarromModes({
    super.key,
    required this.selected,
    this.canSelect,
    this.onSelect,
  });

  final int selected;
  final bool Function(int)? canSelect;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final count in <int>[4, if (selected == 3) 3, 2]) ...[
          if (count != 4) const SizedBox(width: 8),
          Flexible(
            child: Semantics(
              selected: selected == count,
              child: OutlinedButton(
                onPressed:
                    onSelect != null &&
                        selected != count &&
                        (canSelect?.call(count) ?? true)
                    ? () => onSelect!(count)
                    : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(100, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: royalCarromInk,
                  disabledForegroundColor: selected == count
                      ? const Color(0xFF221309)
                      : royalCarromInk,
                  disabledBackgroundColor: selected == count
                      ? const Color(0xFFF4B546)
                      : const Color(0xFF1D1530),
                  side: const BorderSide(color: royalCarromGold),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  switch (count) {
                    4 => '٤ لاعبين',
                    3 => '٣ لاعبين',
                    _ => 'لاعبان',
                  },
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

String _arabicNumber(int value) => value.toString().replaceAllMapped(
  RegExp('[0-9]'),
  (match) => '٠١٢٣٤٥٦٧٨٩'[int.parse(match[0]!)],
);

class RoyalCarromPlayer extends StatelessWidget {
  const RoyalCarromPlayer({
    super.key,
    required this.number,
    required this.name,
    this.score,
    this.seconds,
    this.active = false,
    this.winner = false,
    this.onTap,
  });

  final int number;
  final String name;
  final int? score;
  final int? seconds;
  final bool active;
  final bool winner;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(13);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: active ? const Color(0xFF302126) : const Color(0xFF1B132E),
        border: Border.all(color: royalCarromGold, width: active ? 2 : 1),
        borderRadius: radius,
        boxShadow: active
            ? const [BoxShadow(color: Color(0x99FFA629), blurRadius: 9)]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: royalCarromGold, width: 1.5),
                  ),
                  child: SizedBox.square(
                    dimension: 25,
                    child: Center(
                      child: Text(
                        _arabicNumber(number),
                        style: const TextStyle(
                          color: royalCarromGold,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: royalCarromInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (score case final points?)
                        Container(
                          margin: const EdgeInsets.only(top: 3),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF322943),
                            border: Border.all(color: const Color(0xFF756987)),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_arabicNumber(points)} نقطة',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: royalCarromInk,
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (seconds case final time?)
                  Semantics(
                    label: 'الثواني المتبقية',
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: Color(0xFFC8222A),
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(
                        dimension: 25,
                        child: Center(
                          child: Text(
                            _arabicNumber(time),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else if (winner)
                  const Icon(
                    Icons.emoji_events,
                    size: 17,
                    color: royalCarromGold,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
