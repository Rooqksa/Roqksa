// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/vip_entrance_clips.dart';
import '../vip_kit/vip_kit_collection.dart';

class VipEntranceClipsAdminScreen extends StatefulWidget {
  const VipEntranceClipsAdminScreen({super.key});

  @override
  State<VipEntranceClipsAdminScreen> createState() =>
      _VipEntranceClipsAdminScreenState();
}

class _VipEntranceClipsAdminScreenState
    extends State<VipEntranceClipsAdminScreen> {
  static const _service = VipEntranceClips();
  late final _streams = {
    for (final kit in VipKitCollection.values) kit: _service.watch(kit.level),
  };
  bool _busy = false;

  Future<void> _change(VipKitCollection kit, {bool remove = false}) async {
    setState(() => _busy = true);
    String? message;
    try {
      if (remove) {
        await _service.remove(kit.level);
        message = 'أزيل مقطع الدخول من VIP ${kit.level}.';
      } else {
        final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
        if (file == null || !mounted) return;
        if (await file.length() > VipEntranceClips.maxBytes)
          throw const FormatException();
        await _service.save(kit.level, await file.readAsBytes());
        message = 'حُفظ مقطع الدخول لـ VIP ${kit.level}.';
      }
    } on FormatException {
      message = 'اختر مقطع MP4 بحجم ٦ ميغابايت أو أقل.';
    } catch (_) {
      message = 'تعذّر تحديث مقطع الدخول.';
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (message != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('مقاطع دخول VIP الرسمي')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_busy) const LinearProgressIndicator(),
              for (final kit in VipKitCollection.values)
                StreamBuilder<bool>(
                  stream: _streams[kit],
                  builder: (context, snapshot) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('VIP ${kit.level} · ${kit.label}'),
                          if (snapshot.hasError)
                            const Text('تعذّر قراءة إعداد المقطع.')
                          else if (!snapshot.hasData)
                            const LinearProgressIndicator()
                          else
                            Text(snapshot.data! ? 'المقطع مفعّل' : 'بدون مقطع'),
                          Wrap(
                            children: [
                              TextButton.icon(
                                onPressed: _busy ? null : () => _change(kit),
                                icon: const Icon(Icons.video_library_outlined),
                                label: Text(snapshot.data == true
                                    ? 'تبديل المقطع'
                                    : 'اختيار مقطع'),
                              ),
                              if (snapshot.data == true)
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _change(kit, remove: true),
                                  child: const Text('إيقاف المقطع'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
