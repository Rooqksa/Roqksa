// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/vip_avatar_frames_service.dart';
import '../widgets/vip_avatar_frame.dart';
import '../services/vip_entrance_clips.dart';
import 'svga_pack_admin_screen.dart';

class VipAvatarFramesAdminScreen extends StatefulWidget {
  const VipAvatarFramesAdminScreen({super.key});

  @override
  State<VipAvatarFramesAdminScreen> createState() =>
      _VipAvatarFramesAdminScreenState();
}

class _VipAvatarFramesAdminScreenState
    extends State<VipAvatarFramesAdminScreen> {
  final _service = const VipAvatarFramesService();
  late final _frames = _service.watch();
  bool _saving = false;

  Future<void> _pickFrame(int level, int current) async {
    VipEntranceFormat? ring;
    try {
      ring = await const VipEntranceClips().watchSlot('ring').first.timeout(const Duration(seconds: 5));
    } catch (_) {
      // Existing frames remain selectable when the uploaded frame is unavailable.
    }
    if (!mounted) return;
    final frame = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: FractionallySizedBox(
          heightFactor: .80,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'اختر إطار VIP $level',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 125,
                    mainAxisExtent: 105,
                  ),
                  itemCount: ring == null ? VipAvatarFramesService.count : VipAvatarFramesService.frameCount,
                  itemBuilder: (context, index) {
                    final option = index + 1;
                    return Semantics(
                      selected: current == option,
                      child: Card(
                        child: InkWell(
                          onTap: () => Navigator.of(context).pop(option),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              VipAvatarFramePreview(frame: option, size: 62),
                              Text(option == 20 ? 'ذهبي ناري' : 'إطار $option'),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || frame == null || frame == current) return;
    setState(() => _saving = true);
    try {
      await _service.assign(level: level, frame: frame);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حفظ إطار VIP $level')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ الإطار. حاول مرة ثانية.')),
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
      appBar: AppBar(title: const Text('إطارات مستويات VIP')),
      body: StreamBuilder<List<int>>(
        stream: _frames,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذّر تحميل إعدادات الإطارات.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final frames = snapshot.data!;
          return Column(
            children: [
              if (_saving) const LinearProgressIndicator(),
              ListTile(
                title: const Text('إطار اللهب الذهبي · SVGA'),
                subtitle: const Text('استيراد الحزمة الأصلية ثم اختيار المستوى'),
                onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => const SvgaPackAdminScreen(),
                )),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: frames.length,
                  itemBuilder: (context, index) => ListTile(
                    leading: VipAvatarFramePreview(
                      frame: frames[index],
                      size: 48,
                    ),
                    title: Text(
                      'VIP ${index + 1}',
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                    ),
                    subtitle: Text('الإطار ${frames[index]}'),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: _saving
                        ? null
                        : () => _pickFrame(index + 1, frames[index]),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
