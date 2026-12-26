import 'package:flutter/material.dart';

enum RankPart { badge, sample, jewel, frame, bubble, entry }

// Pixel coordinates in the original 864 x 1152 transparent artwork.
class RankArt extends StatelessWidget {
  const RankArt(this.level, this.part, {super.key});
  final int level;
  final RankPart part;
  static const edges = [10,69,129,188,247,306,366,424,483,542,
    601,660,719,778,840,899,959,1018,1078,1147];
  static const inks = [0xff589d98,0xff599992,0xff579b94,0xff21ba62,
    0xff24c368,0xff00f67c,0xff12f960,0xff77e8a5,0xff428dff,0xff418aff,
    0xff98caff,0xffdfacff,0xffffd253,0xffffbc52,0xffff3838,0xffff5159,
    0xffff83bd,0xffdc74ff,0xffff6223];
  static Color ink(int level) => Color(inks[level-1]);

  @override
  Widget build(BuildContext context) {
    if (level < 1 || level > 19) return const SizedBox.shrink();
    final (left,right) = switch(part) {
      RankPart.badge => (9,98),
      RankPart.sample => (102,225),
      RankPart.jewel => (180,225),
      RankPart.frame => (285,361),
      RankPart.bubble => (421,599),
      RankPart.entry => (646,851),
    };
    final top = edges[level-1];
    return FittedBox(
      fit: part == RankPart.bubble || part == RankPart.entry ? BoxFit.fill : BoxFit.contain,
      child: SizedBox(
        width: (right-left).toDouble(), height: (edges[level]-top).toDouble(),
        child: Stack(children: [
          Positioned(left: -left.toDouble(), top: -top.toDouble(),
            width: 864, height: 1152, child: Image.asset(
              'assets/royal-vip/official-ranks.webp',
              excludeFromSemantics: true, filterQuality: FilterQuality.medium,
            )),
        ]),
      ),
    );
  }
}

class RankPortrait extends StatefulWidget {
  const RankPortrait(this.level, this.size, {super.key, this.portrait});
  final int level;
  final double size;
  final Widget? portrait;
  @override
  State<RankPortrait> createState() => _RankPortraitState();
}

class _RankPortraitState extends State<RankPortrait> with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1450));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.stop();
      pulse.value = 0;
    } else if (!pulse.isAnimating) {
      pulse.repeat(reverse: true);
    }
  }
  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return SizedBox.square(dimension: size, child: Stack(
      alignment: Alignment.center, clipBehavior: Clip.none,
      children: [
        if (widget.portrait != null)
          SizedBox.square(dimension: size * (widget.level < 10 ? .68 : .56),
            child: ClipOval(child: widget.portrait)),
        Positioned.fill(child: IgnorePointer(child: AnimatedBuilder(
          animation: pulse,
          child: Transform.scale(scale: 1.22, child: RankArt(widget.level, RankPart.frame)),
          builder: (_, child) => Transform.rotate(angle: (pulse.value-.5)*.10,
            child: Transform.scale(scale: 1 + .045*pulse.value, child: child)),
        ))),
      ],
    ));
  }
}

class RankName extends StatelessWidget {
  const RankName(this.level, this.name, {super.key, this.size = 15});
  final int level;
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    if (![4,9,14].contains(level))
      SizedBox.square(dimension: size, child: RankArt(level, RankPart.jewel)),
    Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
      style: TextStyle(fontWeight: FontWeight.w900, fontSize: size,
        color: RankArt.ink(level), shadows: const [Shadow(blurRadius: 4)]))),
  ]);
}

class RankEntry extends StatelessWidget {
  const RankEntry(this.level, this.name, this.photo, {super.key});
  final int level;
  final String name;
  final String? photo;
  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.centerRight,
    child: SizedBox(width: 218, height: 64, child: FittedBox(child: SizedBox(
      width: 205, height: 60, child: Stack(children: [
        Positioned(left: 20, top: 13, child: CircleAvatar(radius: 17,
          backgroundImage: photo?.startsWith('https://') == true ? NetworkImage(photo!) : null,
          child: photo?.startsWith('https://') == true ? null : const Icon(Icons.person))),
        Positioned.fill(child: RankArt(level, RankPart.entry)),
        Positioned.fill(left: 65, right: 18, child: Center(child: Text('انضم $name',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold,
            shadows: [Shadow(blurRadius: 5),Shadow(blurRadius: 3)])))),
      ]),
    ))));
}

class RankPreview extends StatelessWidget {
  const RankPreview(this.level, {super.key,this.frame,this.bubble});
  final int? frame,bubble;
  final int level;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        RankPortrait(frame??level, 64, portrait: const CircleAvatar(child: Icon(Icons.person))),
        SizedBox(width: 104, height: 52, child: RankArt(level, RankPart.sample)),
        SizedBox(width: 76, height: 52, child: RankArt(level, RankPart.badge)),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        for (final part in [RankPart.entry, RankPart.bubble])
          Expanded(child: AspectRatio(aspectRatio: 3.2, child: RankArt(part==RankPart.bubble?(bubble??level):level, part))),
      ]),
    ]),
  );
}
