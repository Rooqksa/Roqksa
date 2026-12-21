// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'vip_kit_art.dart';
import 'vip_kit_collection.dart';
import 'vip_kit_design.dart';

enum VipStageItem {
  crest('العرض', Icons.diamond_outlined),
  profile('البروفايل', Icons.account_circle_outlined),
  mic('المايك', Icons.mic_none_rounded),
  bubble('الفقاعة', Icons.chat_bubble_outline),
  entry('الدخول', Icons.motion_photos_on_outlined),
  badge('الشارة', Icons.workspace_premium_outlined),
  nameplate('الاسم', Icons.badge_outlined),
  wave('الموجة', Icons.graphic_eq),
  card('البطاقة', Icons.credit_card_outlined),
  mini('الإطار المصغّر', Icons.crop_portrait_outlined);

  const VipStageItem(this.title, this.icon);
  final String title;
  final IconData icon;
}

class VipKitStage extends StatelessWidget {
  const VipKitStage({
    super.key,
    required this.design,
    required this.motion,
    required this.item,
    required this.avatar,
    required this.select,
    required this.upload,
    required this.enter,
    this.removeClip,
    this.clip,
    this.collection,
    required this.memberName,
  });

  final VipKitDesign design;
  final Animation<double> motion;
  final VipStageItem item;
  final Widget avatar;
  final ValueChanged<VipStageItem> select;
  final VoidCallback? upload;
  final VoidCallback enter;
  final VoidCallback? removeClip;
  final Widget? clip;
  final VipKitCollection? collection;
  final String memberName;

  @override
  Widget build(BuildContext context) {
    final metal = collection?.metal ?? design.metal;
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: metal.metal.withValues(alpha: .42)),
            gradient: RadialGradient(
              center: const Alignment(0, -.20),
              radius: .77,
              colors: [metal.shade, const Color(0xFF0D0B13)],
            ),
          ),
          child: AspectRatio(
            aspectRatio: item == VipStageItem.crest &&
                    (collection == VipKitCollection.gold ||
                        (collection != null && clip != null))
                ? .85
                : 1.01,
            child: Stack(
              alignment: Alignment.center,
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(painter: _StagePainter(metal, motion)),
                ),
                Positioned(
                  top: 17,
                  left: 0,
                  right: 0,
                  child: Text(
                    'VIP ${design.level}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: metal.metal,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                    ),
                  ),
                ),
                Positioned.fill(
                  top: 50,
                  bottom: 50,
                  left: 17,
                  right: 17,
                  child: Center(child: _scene()),
                ),
                Positioned(
                  bottom: 16,
                  left: 8,
                  right: 8,
                  child: Text(
                    collection?.label ?? design.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: metal.metal,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 3,
          children: [
            for (final option in VipStageItem.values.take(
              collection == null ? 6 : VipStageItem.values.length,
            ))
              TextButton(
                key: ValueKey('vip-scene-${option.name}'),
                onPressed: () => select(option),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  minimumSize: const Size(46, 40),
                  foregroundColor:
                      option == item ? metal.metal : const Color(0xFFD0C5D3),
                  backgroundColor: option == item ? metal.shade : null,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(option.icon, size: 19),
                    const SizedBox(height: 4),
                    Text(option.title, style: const TextStyle(fontSize: 11)),
                  ],
                ),
              ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (item == VipStageItem.entry)
              FilledButton.icon(
                key: const ValueKey('vip-entrance-preview'),
                onPressed: enter,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('شغّل الدخول'),
              )
            else
              OutlinedButton.icon(
                key: const ValueKey('vip-upload-clip'),
                onPressed: upload,
                icon: const Icon(Icons.video_library_outlined),
                label: Text(
                  removeClip == null ? 'اختر مقطع من جهازك' : 'تبديل المقطع',
                ),
              ),
            if (removeClip != null && item == VipStageItem.crest)
              IconButton(
                onPressed: removeClip,
                tooltip: 'إزالة المقطع',
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
      ],
    );
  }

  Widget _scene() {
    final kit = collection;
    if (kit == null) {
      return _standardScene();
    }
    return switch (item) {
      VipStageItem.crest => VipCinematicFrame(
          collection: kit,
          child: clip ??
              ColoredBox(
                color: const Color(0xFF0F0B13),
                child: Center(
                  child: IconButton(
                    tooltip: 'اختر مقطع من جهازك',
                    onPressed: upload,
                    icon: Icon(
                      Icons.video_library_outlined,
                      color: kit.metal.metal,
                      size: 35,
                    ),
                  ),
                ),
              ),
        ),
      VipStageItem.profile => _frameAndWave(kit, 'profile'),
      VipStageItem.mic => _frameAndWave(kit, 'mic'),
      VipStageItem.bubble => VipCollectionLettering(
          collection: kit,
          motion: motion,
          part: 'bubble',
          title: '$memberName · حيّاكم في المجلس',
        ),
      VipStageItem.entry => _room(),
      VipStageItem.badge =>
        Transform.scale(scale: 2.4, child: VipKitBadge(design)),
      VipStageItem.nameplate => SizedBox(
          width: 182,
          child: VipCollectionLettering(
            collection: kit,
            motion: motion,
            part: 'name',
            title: memberName,
          ),
        ),
      VipStageItem.wave => SizedBox.square(
          dimension: 158,
          child: VipCollectionWave(kit, motion),
        ),
      VipStageItem.card => VipCollectionArt(kit, 'card'),
      VipStageItem.mini => VipCollectionArt(kit, 'mini'),
    };
  }

  Widget _frameAndWave(VipKitCollection kit, String part) => Row(
        textDirection: TextDirection.ltr,
        children: [
          Expanded(
            flex: 8,
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(child: VipCollectionArt(kit, part)),
                  FractionallySizedBox(
                    widthFactor: .43,
                    heightFactor: .43,
                    child: ClipOval(child: avatar),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: AspectRatio(
              aspectRatio: 1,
              child: VipCollectionWave(kit, motion),
            ),
          ),
        ],
      );

  Widget _standardScene() => switch (item) {
        VipStageItem.crest => clip == null
            ? Padding(
                padding: const EdgeInsets.all(9), child: VipMascot(design))
            : LayoutBuilder(
                builder: (context, bounds) => SizedBox(
                  width: bounds.maxWidth * .88,
                  height: bounds.maxHeight * .86,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: design.metal.metal, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: design.metal.glow.withValues(alpha: .45),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: clip,
                    ),
                  ),
                ),
              ),
        VipStageItem.profile => VipKitFrame(
            design: design,
            motion: motion,
            avatar: avatar,
          ),
        VipStageItem.mic => Padding(
            padding: const EdgeInsets.all(23),
            child: VipKitFrame(
              design: design,
              motion: motion,
              avatar: avatar,
              mic: true,
            ),
          ),
        VipStageItem.bubble => VipKitStrip(
            design: design,
            motion: motion,
            title: 'حيّاكم في مجلس همس الخليج',
          ),
        VipStageItem.entry => _room(),
        VipStageItem.nameplate ||
        VipStageItem.wave ||
        VipStageItem.card ||
        VipStageItem.mini =>
          const SizedBox.shrink(),
        VipStageItem.badge => Transform.scale(
            scale: 2.4,
            child: VipKitBadge(design),
          ),
      };

  Widget _room() => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'مجلس همس الخليج',
            style: TextStyle(
              color: design.metal.metal,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (var index = 0; index < 6; index++)
                Container(
                  height: 43,
                  width: 43,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF140F1B),
                    border: Border.all(
                      color: design.metal.metal.withValues(alpha: .45),
                    ),
                  ),
                  child: index == 0
                      ? ClipOval(child: avatar)
                      : const Icon(Icons.mic_none, size: 17),
                ),
            ],
          ),
        ],
      );
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.metal, this.motion) : super(repaint: motion);
  final VipMetal metal;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .33;
    final color = metal.metal;
    final paint = Paint()..style = PaintingStyle.stroke;
    for (final (multiplier, alpha) in [(1.05, .36), (1.12, .16), (1.19, .09)]) {
      canvas.drawCircle(
        center,
        radius * multiplier,
        paint..color = color.withValues(alpha: alpha),
      );
    }
    final base = math.pi * 2 / 12;
    for (var i = 0; i < 12; i++) {
      final point = center + Offset.fromDirection(i * base, radius * 1.12);
      canvas.drawCircle(
        point,
        i % 3 == 0 ? 3 : 1,
        paint..color = color.withValues(alpha: .55),
      );
    }
    final floor = Rect.fromCenter(
      center: center.translate(0, radius * .86),
      width: radius * 1.8,
      height: radius * .24,
    );
    canvas.drawOval(
      floor,
      Paint()
        ..shader = RadialGradient(
          colors: [metal.glow.withValues(alpha: .46), Colors.transparent],
        ).createShader(floor),
    );
    for (var i = 0; i < 28; i++) {
      final progress = (i * .617 + motion.value * (1 + i % 2)) % 1;
      final point = center +
          Offset.fromDirection(
            i * 2.335 + progress * .13,
            radius * (.80 + progress * .56),
          );
      canvas.drawCircle(
        point,
        i % 4 == 0 ? 1.6 : .8,
        Paint()
          ..color = color.withValues(alpha: math.sin(progress * math.pi) * .63),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StagePainter oldDelegate) =>
      metal != oldDelegate.metal;
}
