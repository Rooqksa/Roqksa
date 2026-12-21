// ignore_for_file: deprecated_member_use
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/vip_entrance_clips.dart';
import '../services/vip_service.dart';
import '../widgets/vip_svga_entrance.dart';

class VipEntranceClipsAdminScreen extends StatefulWidget {
  const VipEntranceClipsAdminScreen({
    super.key,
    this.service = const VipEntranceClips(),
    this.pickSvga = _pickSvgaFromFiles,
  });

  final VipEntranceClips service;
  final Future<XFile?> Function() pickSvga;

  static Future<XFile?> _pickSvgaFromFiles() => openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
              label: 'SVGA',
              extensions: ['svga'],
              uniformTypeIdentifiers: ['public.data']),
        ],
      );

  @override
  State<VipEntranceClipsAdminScreen> createState() =>
      _VipEntranceClipsAdminScreenState();
}

class _VipEntranceClipsAdminScreenState
    extends State<VipEntranceClipsAdminScreen> {
  VipEntranceClips get _service => widget.service;
  int _level = 1;
  late var _stream = _service.watch(_level);
  bool _busy = false;

  Future<void> _change(VipEntranceFormat? format) async {
    final level = _level;
    setState(() => _busy = true);
    String? message;
    try {
      if (format == null) {
        await _service.remove(level);
        message = 'أوقِفت الدخولية المرفوعة لـ VIP $level.';
      } else {
        final file = format == VipEntranceFormat.svga
            ? await widget.pickSvga()
            : await ImagePicker().pickVideo(source: ImageSource.gallery);
        if (file == null || !mounted) return;
        if (await file.length() > VipEntranceClips.maxBytes ||
            (format == VipEntranceFormat.svga &&
                !file.name.toLowerCase().endsWith('.svga'))) {
          throw const FormatException();
        }
        final bytes = await file.readAsBytes();
        if (format == VipEntranceFormat.svga) {
          try {
            final movie = await decodeVipEntranceSvga(bytes);
            movie.dispose();
          } on FormatException {
            rethrow;
          } catch (_) {
            throw const FormatException();
          }
          if (!mounted) return;
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('معاينة دخولية VIP $level'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  SizedBox(
                      height: 200,
                      width: 280,
                      child: VipSvgaEntrance(load: () async => bytes)),
                ],
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('حفظ الدخولية')),
              ],
            ),
          );
          if (!mounted || confirmed != true) return;
        }
        await _service.save(level, bytes, format: format);
        message = 'حُفظت دخولية ${format.name.toUpperCase()} لـ VIP $level.';
      }
    } on FormatException catch (error) {
      message = error.message == 'matte'
          ? 'ملف SVGA يستخدم أقنعة طبقات غير مدعومة.'
          : format == VipEntranceFormat.svga
              ? 'اختر ملف SVGA 2.0 صالحًا بحجم حتى ٦ ميغابايت.'
              : 'اختر مقطع MP4 بحجم ٦ ميغابايت أو أقل.';
    } catch (_) {
      message = 'تعذّر تحديث دخولية VIP.';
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
          appBar: AppBar(title: const Text('دخوليات VIP الرسمية')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<int>(
                initialValue: _level,
                decoration: const InputDecoration(labelText: 'مستوى VIP'),
                items: [
                  for (var level = 1;
                      level <= VipService.officialLevelCount;
                      level++)
                    DropdownMenuItem(value: level, child: Text('VIP $level')),
                ],
                onChanged: _busy
                    ? null
                    : (level) {
                        if (level == null || level == _level) return;
                        setState(() {
                          _level = level;
                          _stream = _service.watch(level);
                        });
                      },
              ),
              const SizedBox(height: 16),
              if (_busy) const LinearProgressIndicator(),
              StreamBuilder<VipEntranceFormat?>(
                key: ValueKey(_level),
                stream: _stream,
                builder: (context, snapshot) {
                  final current = snapshot.data;
                  final ready =
                      snapshot.connectionState == ConnectionState.active &&
                          !snapshot.hasError;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (snapshot.hasError)
                            const Text('تعذّر قراءة الدخولية.')
                          else if (!ready)
                            const LinearProgressIndicator()
                          else
                            Text(current == null
                                ? 'الدخولية الافتراضية'
                                : 'الدخولية الحالية · ${current.name.toUpperCase()}'),
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                onPressed: _busy || !ready
                                    ? null
                                    : () => _change(VipEntranceFormat.svga),
                                icon: const Icon(Icons.folder_open),
                                label: const Text('اختيار SVGA من الملفات'),
                              ),
                              if (_level >= 18)
                                TextButton.icon(
                                  onPressed: _busy || !ready
                                      ? null
                                      : () => _change(VipEntranceFormat.mp4),
                                  icon:
                                      const Icon(Icons.video_library_outlined),
                                  label: const Text('اختيار MP4 من الصور'),
                                ),
                              if (current == VipEntranceFormat.svga)
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () {
                                          final level = _level;
                                          showDialog<void>(
                                              context: context,
                                              builder: (context) => AlertDialog(
                                                    title: Text(
                                                        'معاينة دخولية VIP $level'),
                                                    content: SizedBox(
                                                        width: 280,
                                                        height: 200,
                                                        child: VipSvgaEntrance(
                                                          load: () => _service
                                                              .playback(level,
                                                                  format:
                                                                      VipEntranceFormat
                                                                          .svga),
                                                        )),
                                                  ));
                                        },
                                  child: const Text('تشغيل الدخولية'),
                                ),
                              if (current != null)
                                TextButton(
                                  onPressed: _busy ? null : () => _change(null),
                                  child:
                                      const Text('العودة للدخولية الافتراضية'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
}
