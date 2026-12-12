// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/vip_room_visuals.dart';
import '../widgets/balanced_mic_wave.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/vip_chat_style.dart';
import '../widgets/vip_mic_frame.dart';

class VipRoomVisualsAdminScreen extends StatefulWidget {
  const VipRoomVisualsAdminScreen({super.key});

  @override
  State<VipRoomVisualsAdminScreen> createState() =>
      _VipRoomVisualsAdminScreenState();
}

class _VipRoomVisualsAdminScreenState extends State<VipRoomVisualsAdminScreen> {
  static const _service = VipRoomVisualService();
  late final _settings = _service.watch();
  int _level = 6;
  bool _saving = false;

  Future<void> _choose(VipRoomEffect effect, VipRoomVisuals visual) async {
    var hsv = HSVColor.fromColor(visual.colorFor(effect));
    final result = await showDialog<Color>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final color = hsv.toColor();
          return AlertDialog(
            title: Text('${effect.label} · VIP ${visual.level}'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(backgroundColor: color),
                const Text('درجة اللون'),
                Slider(
                  activeColor: color,
                  value: hsv.hue,
                  max: 360,
                  onChanged: (value) => update(() => hsv = hsv.withHue(value)),
                ),
                const Text('التشبّع'),
                Slider(
                  activeColor: color,
                  value: hsv.saturation,
                  onChanged: (value) =>
                      update(() => hsv = hsv.withSaturation(value)),
                ),
                const Text('السطوع'),
                Slider(
                  activeColor: color,
                  value: hsv.value,
                  onChanged: (value) =>
                      update(() => hsv = hsv.withValue(value)),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, color),
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _saving = true);
    try {
      await _service.setColor(visual.level, effect, result);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تم حفظ لون التأثير.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ اللون. حاول مرة أخرى.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('مظهر VIP في الروم')),
      body: StreamBuilder<Map<int, Map<String, dynamic>>>(
        stream: _settings,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذّر تحميل إعدادات مظهر VIP.'));
          }
          final settings = snapshot.data;
          if (settings == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final visual = VipRoomVisuals.forLevel(_level, settings[_level])!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<int>(
                initialValue: _level,
                decoration: const InputDecoration(labelText: 'مستوى VIP'),
                items: [
                  for (final level in VipRoomVisuals.levels)
                    DropdownMenuItem(value: level, child: Text('VIP $level')),
                ],
                onChanged: _saving
                    ? null
                    : (level) {
                        if (level != null) setState(() => _level = level);
                      },
              ),
              const SizedBox(height: 18),
              Center(
                child: SizedBox.square(
                  dimension: 106,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: BalancedMicWave(
                          volume: .8,
                          color: visual.colorFor(VipRoomEffect.wave),
                          rings: visual.waveRings,
                        ),
                      ),
                      const RoomMemberAvatar(radius: 33),
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: VipMicFrame(
                            colors: visual.frameColors,
                            animate: visual.animatedFrame,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: VipChatBubble(
                  level: visual.level,
                  color: visual.colorFor(VipRoomEffect.bubble),
                  backgroundColors: visual.bubbleColors,
                  text: 'معاينة فقاعة الدردشة',
                ),
              ),
              const SizedBox(height: 12),
              for (final effect in VipRoomEffect.values)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: visual.colorFor(effect),
                    radius: 13,
                  ),
                  title: Text(effect.label),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _saving ? null : () => _choose(effect, visual),
                ),
            ],
          );
        },
      ),
    ),
  );
}
