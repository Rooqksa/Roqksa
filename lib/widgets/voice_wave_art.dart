// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/voice_wave_catalog.dart';
import 'animated_voice_wave.dart';

class VoiceWaveArt extends StatelessWidget {
  const VoiceWaveArt({
    super.key,
    required this.id,
    required this.size,
    this.boostGlow = false,
    this.animate = false,
    this.volume = .8,
  });

  final int id;
  final double size;
  final bool boostGlow;
  final bool animate;
  final double volume;

  // Preserve the glowing colors while converting the dark atlas backing to
  // transparency, so the ring inherits the store or room surface behind it.
  static const _removeBacking = ColorFilter.matrix([
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    .85, .85, .85, 0, -62,
  ]);
  static const _brightRing = ColorFilter.matrix([
    1.24, 0, 0, 0, -6,
    0, 1.24, 0, 0, -6,
    0, 0, 1.24, 0, -6,
    1.10, 1.10, 1.10, 0, -74,
  ]);

  @override
  Widget build(BuildContext context) {
    if (VoiceWaveCollection.isAnimated(id)) {
      return AnimatedVoiceWave(id: id, size: size, animate: animate, volume: volume);
    }
    const columns = 5;
    const rows = VoiceWaveCollection.designsPerCollection ~/ columns;
    final offset = (id - 1) % VoiceWaveCollection.designsPerCollection;
    final atlas = (id - 1) ~/ VoiceWaveCollection.designsPerCollection + 1;
    return SizedBox.square(
      dimension: size,
      child: ClipPath(
        clipper: const _WaveRingClipper(),
        child: ColorFiltered(
          colorFilter: boostGlow ? _brightRing : _removeBacking,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: columns * size,
              maxWidth: columns * size,
              minHeight: rows * size,
              maxHeight: rows * size,
              child: Transform.translate(
                offset: Offset(
                  -(offset % columns) * size,
                  -(offset ~/ columns) * size,
                ),
                child: Image.asset(
                  'assets/voice-waves/$atlas.webp',
                  excludeFromSemantics: true,
                  fit: BoxFit.fill,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WaveRingClipper extends CustomClipper<Path> {
  const _WaveRingClipper();

  @override
  Path getClip(Size size) {
    final center = size.center(Offset.zero);
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: size.shortestSide * .22));
  }

  @override
  bool shouldReclip(_WaveRingClipper oldClipper) => false;
}

class VoiceWaveCollectionPicker extends StatelessWidget {
  const VoiceWaveCollectionPicker({
    super.key,
    required this.collection,
    required this.onChanged,
  });

  final VoiceWaveCollection collection;
  final ValueChanged<VoiceWaveCollection> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<VoiceWaveCollection>(
    initialValue: collection,
    decoration: const InputDecoration(labelText: 'مجموعة الموجات'),
    isExpanded: true,
    items: [
      for (final entry in VoiceWaveCollection.values)
        DropdownMenuItem(value: entry, child: Text(entry.label)),
    ],
    onChanged: (value) {
      if (value != null) onChanged(value);
    },
  );
}
