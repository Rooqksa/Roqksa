// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/voice_wave_catalog.dart';
import '../widgets/voice_wave_art.dart';

class VoiceWaveDetailsScreen extends StatefulWidget {
  const VoiceWaveDetailsScreen({
    super.key,
    required this.id,
    required this.listing,
  });

  final int id;
  final VoiceWaveListing listing;

  @override
  State<VoiceWaveDetailsScreen> createState() => _VoiceWaveDetailsScreenState();
}

class _VoiceWaveDetailsScreenState extends State<VoiceWaveDetailsScreen>
    with SingleTickerProviderStateMixin {
  static const _wine = Color(0xFF350B22);
  static const _gold = Color(0xFFFFC66D);
  static const _cream = Color(0xFFFFF1E4);
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final _scale = _controller.drive(Tween(begin: 1.0, end: 1.07));
  bool _previewing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePreview(bool reduceMotion) {
    setState(() => _previewing = !_previewing);
    if (_previewing && !reduceMotion) {
      _controller.repeat(reverse: true);
    } else {
      _controller.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = VoiceWaveListing.labelFor(widget.id);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _wine,
        appBar: AppBar(
          backgroundColor: _wine,
          foregroundColor: _cream,
          centerTitle: true,
          title: const Text('موجة الصوت'),
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -.3),
              radius: 1.05,
              colors: [Color(0xFF571533), _wine, Color(0xFF28091B)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  children: [
                    Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox.square(
                          dimension: 224,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              ScaleTransition(
                                scale: _scale,
                                child: VoiceWaveArt(id: widget.id, size: 224),
                              ),
                              Icon(
                                _previewing ? Icons.mic : Icons.mic_none,
                                size: 56,
                                color: _gold,
                                shadows: const [
                                  Shadow(color: Color(0xA9FF943D), blurRadius: 16),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: _cream,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.listing.priceLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _cream),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => _togglePreview(reduceMotion),
                      style: FilledButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: _wine,
                        minimumSize: const Size.fromHeight(50),
                      ),
                      icon: Icon(_previewing ? Icons.stop : Icons.play_arrow),
                      label: Text(_previewing ? 'إيقاف المعاينة' : 'معاينة'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
