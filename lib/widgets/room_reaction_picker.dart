// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/room_appearance_service.dart';
import '../services/room_reaction_service.dart';

const roomReactionPackNames = [
  'الوجوه اللامعة', 'فيسات بالشماغ', 'قلوب واحتفال', 'فيسات خيالية',
];

class RoomReactionSticker extends StatelessWidget {
  const RoomReactionSticker({
    super.key,
    required this.reaction,
    required this.size,
    this.kissFacesLeft,
  });

  final RoomReaction reaction;
  final double size;
  final bool? kissFacesLeft;

  @override
  Widget build(BuildContext context) {
    if (reaction.isDoubleKiss) {
      final faceSize = kissFacesLeft == null ? size / 2 : size;
      final face = Image.asset(
        'assets/reactions/double-kiss-face.webp',
        width: faceSize,
        height: faceSize,
        excludeFromSemantics: true,
      );
      if (kissFacesLeft case final bool flip) {
        return Transform.flip(flipX: flip, child: face);
      }
      return SizedBox.square(
        dimension: size,
        child: Row(
          textDirection: TextDirection.ltr,
          children: [face, Transform.flip(flipX: true, child: face)],
        ),
      );
    }

    final column = reaction.sticker % 4;
    final row = reaction.sticker ~/ 4;
    return SizedBox.square(
      dimension: size,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment(-1 + column * 2 / 3, -1 + row.toDouble()),
          minWidth: size * 4,
          maxWidth: size * 4,
          minHeight: size * 3,
          maxHeight: size * 3,
          child: Image.asset(
            'assets/reactions/pack-${reaction.pack}.webp',
            fit: BoxFit.fill,
            excludeFromSemantics: true,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

class RoomReactionPicker extends StatefulWidget {
  const RoomReactionPicker({
    super.key,
    required this.freePacks,
    required this.subscription,
  });

  final Stream<Set<int>>? freePacks;
  final Stream<RoomAppearanceSubscription>? subscription;

  @override
  State<RoomReactionPicker> createState() => _RoomReactionPickerState();
}

class _RoomReactionPickerState extends State<RoomReactionPicker> {
  int _pack = 1;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: SafeArea(
      top: false,
      child: StreamBuilder<Set<int>>(
        initialData: RoomReactionService.defaultFreePacks,
        stream: widget.freePacks,
        builder: (context, access) => StreamBuilder<RoomAppearanceSubscription>(
          stream: widget.subscription,
          builder: (context, plan) {
            final free = access.data ?? RoomReactionService.defaultFreePacks;
            final subscribed = plan.data?.active == true;
            final unlocked = free.contains(_pack) || subscribed;
            final stickers = List.generate(
              RoomReactionService.stickersPerPack,
              (index) => RoomReaction(_pack, index),
            );
            if (_pack == RoomReactionService.doubleKissPack) {
              stickers.insert(3, const RoomReaction(
                RoomReactionService.doubleKissPack,
                RoomReactionService.doubleKissSticker,
              ));
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('فيسات الروم',
                    style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (var pack = 1; pack <= RoomReactionService.packCount; pack++)
                        ChoiceChip(
                          selected: _pack == pack,
                          avatar: Icon(free.contains(pack) ? Icons.tag : Icons.lock_outline, size: 15),
                          label: Text('$pack · ${free.contains(pack) ? 'مجاني' : 'اشتراك'}'),
                          onSelected: (_) => setState(() => _pack = pack),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(roomReactionPackNames[_pack - 1],
                    style: const TextStyle(color: Color(0xFFD0E5FF))),
                  if (!unlocked)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('هذه الباقة ضمن اشتراك أشكال الروم.',
                        style: TextStyle(color: Color(0xFFB7C9DF))),
                    ),
                  GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (final reaction in stickers)
                        IconButton(
                          tooltip: reaction.isDoubleKiss
                              ? 'البوسة المزدوجة'
                              : 'الفيس ${reaction.sticker + 1}',
                          onPressed: unlocked ? () => Navigator.pop(context, reaction) : null,
                          icon: Opacity(
                            opacity: unlocked ? 1 : .55,
                            child: RoomReactionSticker(
                              reaction: reaction, size: 48,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class RoomReactionPackControl extends StatefulWidget {
  const RoomReactionPackControl({super.key});

  @override
  State<RoomReactionPackControl> createState() => _RoomReactionPackControlState();
}

class _RoomReactionPackControlState extends State<RoomReactionPackControl> {
  static const _service = RoomReactionService();
  late final _freePacks = _service.watchFreePacks();
  bool _saving = false;

  Future<void> _save(int pack, bool enabled) async {
    setState(() => _saving = true);
    try {
      await _service.setPackFree(pack, enabled);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حفظ إعدادات الفيسات.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    leading: const Icon(Icons.emoji_emotions_outlined),
    title: const Text('إدارة باقات الفيسات'),
    subtitle: const Text('اختيار الباقات المجانية وباقات الاشتراك'),
    children: [
      StreamBuilder<Set<int>>(
        stream: _freePacks,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('تعذّر تحميل إعدادات الفيسات.');
          final free = snapshot.data;
          if (free == null) return const LinearProgressIndicator();
          return Column(children: [
            for (var pack = 1; pack <= RoomReactionService.packCount; pack++)
              SwitchListTile(
                title: Text('$pack · ${roomReactionPackNames[pack - 1]}'),
                subtitle: Text(free.contains(pack) ? 'مجانية' : 'للمشتركين'),
                value: free.contains(pack),
                onChanged: _saving ? null : (enabled) => _save(pack, enabled),
              ),
          ]);
        },
      ),
    ],
  );
}
