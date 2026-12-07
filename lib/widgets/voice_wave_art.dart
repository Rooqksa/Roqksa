// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/voice_wave_catalog.dart';

class VoiceWaveArt extends StatelessWidget {
  const VoiceWaveArt({super.key, required this.id, required this.size});

  final int id;
  final double size;

  @override
  Widget build(BuildContext context) {
    const columns = 5;
    const rows = VoiceWaveCollection.designsPerCollection ~/ columns;
    final offset = (id - 1) % VoiceWaveCollection.designsPerCollection;
    final atlas = (id - 1) ~/ VoiceWaveCollection.designsPerCollection + 1;
    return SizedBox.square(
      dimension: size,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: columns * size,
          maxWidth: columns * size,
          minHeight: rows * size,
          maxHeight: rows * size,
          child: Transform.translate(
            offset: Offset(-(offset % columns) * size, -(offset ~/ columns) * size),
            child: Image.asset(
              'assets/voice-waves/$atlas.webp',
              excludeFromSemantics: true,
              fit: BoxFit.fill,
            ),
          ),
        ),
      ),
    );
  }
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
