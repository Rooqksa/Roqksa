// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/voice_wave_catalog.dart';
import '../widgets/voice_wave_art.dart';

class VoiceWaveDetailsScreen extends StatefulWidget {
  const VoiceWaveDetailsScreen({
    super.key,
    required this.uid,
    required this.id,
    required this.listing,
  });

  final String uid;
  final int id;
  final VoiceWaveListing listing;

  @override
  State<VoiceWaveDetailsScreen> createState() => _VoiceWaveDetailsScreenState();
}

class _VoiceWaveDetailsScreenState extends State<VoiceWaveDetailsScreen>
    with SingleTickerProviderStateMixin {
  static const _store = VoiceWaveCatalog();
  static const _gold = Color(0xFFFFC66D);
  static const _cream = Color(0xFFFFF1E4);
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final _scale = _controller.drive(Tween(begin: 1.0, end: 1.07));
  bool _previewing = false;
  bool _busy = false;
  late final _owned = _store.watchOwnership(widget.uid, widget.id);
  late final _equipped = _store.watchEquipped(widget.uid);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePreview(bool reduceMotion) {
    setState(() => _previewing = !_previewing);
    if (_previewing &&
        !reduceMotion &&
        (!VoiceWaveCollection.isAnimated(widget.id) ||
            VoiceWaveCollection.selectedDesigns.containsKey(widget.id))) {
      _controller.repeat(reverse: true);
    } else {
      _controller.reset();
    }
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    var message = success;
    try {
      await action();
    } catch (error) {
      message = error is FormatException
          ? error.message
          : 'تعذّر إكمال العملية. حاول مرة ثانية.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _purchase(VoiceWaveTerm term, int price) async {
    if (price > 0) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('تأكيد شراء الموجة'),
          content: Text('المدة: ${term.label}. تُخصم $price كونز من محفظتك.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تأكيد الشراء'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    await _run(
      () => _store.purchase(widget.uid, widget.id, term, price),
      'أضيفت الموجة إلى حسابك.',
    );
  }

  Widget _storeButtons() => StreamBuilder<bool>(
    stream: _owned,
    builder: (context, ownership) {
      if (ownership.hasError) {
        return const Text(
          'تعذّر التحقق من ملكية الموجة.',
          style: TextStyle(color: _cream),
          textAlign: TextAlign.center,
        );
      }
      if (ownership.data != true) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final term in VoiceWaveTerm.values)
              if (widget.listing.prices[term] case final price?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _actionButton(
                    '${term.label} · ${price == 0 ? 'مجانًا' : '$price كونز'}',
                    Icons.shopping_bag_outlined,
                    ownership.hasData ? () => _purchase(term, price) : null,
                  ),
                ),
          ],
        );
      }
      return StreamBuilder<int?>(
        stream: _equipped,
        builder: (context, equipment) {
          final active = equipment.data == widget.id;
          return _actionButton(
            active ? 'إزالة الموجة من المايك' : 'تركيب على المايك',
            active ? Icons.close : Icons.graphic_eq,
            equipment.connectionState == ConnectionState.waiting ||
                    equipment.hasError
                ? null
                : () => _run(
                    () =>
                        _store.equip(widget.uid, widget.id, equipped: !active),
                    active
                        ? 'تمت إزالة الموجة من المايك.'
                        : 'تم تركيب الموجة على المايك.',
                  ),
          );
        },
      );
    },
  );

  Widget _actionButton(String text, IconData icon, VoidCallback? onTap) =>
      OutlinedButton.icon(
        onPressed: _busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: _gold,
          disabledForegroundColor: Color(0xFFAC9A7E),
          side: const BorderSide(color: _gold),
          minimumSize: const Size.fromHeight(50),
        ),
        icon: Icon(icon),
        label: Text(text),
      );

  @override
  Widget build(BuildContext context) {
    final title = VoiceWaveListing.labelFor(widget.id);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          surfaceTintColor: Colors.transparent,
          foregroundColor: _cream,
          centerTitle: true,
          title: const Text('موجة الصوت'),
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(color: Colors.black),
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
                                child: VoiceWaveArt(
                                  id: widget.id,
                                  size: 224,
                                  animate: _previewing,
                                ),
                              ),
                              Icon(
                                _previewing ? Icons.mic : Icons.mic_none,
                                size: 56,
                                color: _gold,
                                shadows: const [
                                  Shadow(
                                    color: Color(0xA9FF943D),
                                    blurRadius: 16,
                                  ),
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
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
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
                        foregroundColor: Colors.black,
                        minimumSize: const Size.fromHeight(50),
                      ),
                      icon: Icon(_previewing ? Icons.stop : Icons.play_arrow),
                      label: Text(_previewing ? 'إيقاف المعاينة' : 'معاينة'),
                    ),
                    const SizedBox(height: 10),
                    if (widget.listing.prices.isEmpty)
                      _actionButton(
                        'الشراء غير متاح قبل التسعير',
                        Icons.lock_outline,
                        null,
                      )
                    else
                      _storeButtons(),
                    if (_busy) const LinearProgressIndicator(),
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
