import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
// Keep the app's existing Material widgets during the Flutter migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/vip_entrance_clips.dart';
import '../widgets/vip_svga_entrance.dart';

const _packHash = '3beeb0dfbca2218c416460472453fca31a499a96031e85558c94e30eb1e1e2a1';
const _files = {
  'ring': 'gold-flame-vip-ring.svga',
  'car': 'flaming-supercar-arrival.svga',
  'gift50': 'heart-balloon-sky.svga',
  'gift51': 'blue-crystal-rose.svga',
  'gift52': 'room-silver-gift-banner.svga',
  'charge': 'charge-open.svga',
  'agent': 'dollar-shield-agent-plate.svga',
  'great': 'great.svga',
};
const _achievements = {
  'charge': 'مؤثر الشحن',
  'agent': 'شارة وكيل الشحن',
  'great': 'المؤثر الاحتفالي',
};

class SvgaPackAdminScreen extends StatefulWidget {
  const SvgaPackAdminScreen({super.key});

  @override
  State<SvgaPackAdminScreen> createState() => _SvgaPackAdminScreenState();
}

class _SvgaPackAdminScreenState extends State<SvgaPackAdminScreen> {
  static const _service = VipEntranceClips();
  int? _level;
  bool _busy = false;
  final _streams = {
    for (final slot in [..._achievements.keys, 'car']) slot: _service.watchSlot(slot),
  };

  Future<void> _import() async {
    if (_busy) return;
    setState(() => _busy = true);
    String? notice;
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(label: 'ZIP', extensions: ['zip'], uniformTypeIdentifiers: ['public.zip-archive']),
      ]);
      if (file == null || !mounted) return;
      if (await file.length() != 1761861) throw const FormatException('pack');
      final zip = await file.readAsBytes();
      if (sha256.convert(zip).toString() != _packHash) {
        throw const FormatException('pack');
      }
      final archive = ZipDecoder().decodeBytes(zip);
      final result = <String, Uint8List>{};
      for (final entry in _files.entries) {
        final item = archive.findFile('svga-store-free-pack/${entry.value}');
        if (item == null || !item.isFile) throw const FormatException('pack');
        final bytes = Uint8List.fromList(item.content);
        final movie = await decodeVipEntranceSvga(bytes);
        movie.dispose();
        result[entry.key] = bytes;
      }
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('استيراد الملفات الأصلية الثمانية'),
          content: const Text('تُحفظ الأصول في أقسامها بدون تحديد مستويات VIP أو أسعار، وبدون استبدال أي دخولية حالية.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('استيراد')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await _service.importPack(result);
      notice = 'تم استيراد الأصول الثمانية. يمكنك تحديد الإطار والدخولية والأسعار لاحقًا.';
    } on FormatException {
      notice = 'الملف غير مطابق للحزمة الأصلية أو يحتوي على مؤثر غير مدعوم.';
    } catch (_) {
      notice = 'تعذّر استيراد الحزمة. تحقق من الاتصال والصلاحيات.';
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (notice != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
      }
    }
  }

  Future<void> _assignCar() async {
    final level = _level;
    if (_busy || level == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعيين دخولية السيارة'),
        content: Text('ستحل السيارة محل الدخولية المرفوعة للمستوى VIP $level.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    String notice;
    try {
      await _service.assignCar(level);
      notice = 'تم تعيين دخولية السيارة للمستوى VIP $level.';
    } catch (_) {
      notice = 'تعذّر تعيين الدخولية.';
    }
    if (mounted) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('شارات وهدايا إنجاز')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final entry in _achievements.entries)
            StreamBuilder<VipEntranceFormat?>(
              stream: _streams[entry.key],
              builder: (context, snapshot) {
                final ready = snapshot.data == VipEntranceFormat.svga;
                return Card(child: ListTile(
                  title: Text(entry.value),
                  subtitle: Text(snapshot.hasError ? 'تعذر التحميل' : ready ? 'الأصل محفوظ · معاينة' : 'بانتظار استيراد الأصل'),
                  leading: const Icon(Icons.auto_awesome),
                  trailing: ready ? IconButton(
                    icon: const Icon(Icons.play_circle_outline),
                    tooltip: 'معاينة',
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: Text(entry.value),
                        content: SizedBox(width: 280, height: 180,
                          child: VipSvgaEntrance(load: () => _service.playbackSlot(entry.key), repeat: true)),
                      ),
                    ),
                  ) : null,
                ));
              },
            ),
          const Divider(),
          const Text('استيراد الحزمة الأصلية'),
          const Text('يُحفظ الإطار مع الإطارات، والسيارة مع دخوليات VIP، والهدايا الثلاث مع هدايا الروم دون تعيين مستويات أو أسعار.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _import,
            icon: const Icon(Icons.upload_file),
            label: const Text('اختيار ملف ZIP الأصلي'),
          ),
          const Divider(),
          const Text('دخولية السيارة النارية'),
          StreamBuilder<VipEntranceFormat?>(
            stream: _streams['car'],
            builder: (context, snapshot) {
              final ready = snapshot.data == VipEntranceFormat.svga;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!ready) const Text('بانتظار استيراد الأصل'),
                  DropdownButtonFormField<int>(
            initialValue: _level,
            decoration: const InputDecoration(labelText: 'مستوى دخولية السيارة'),
            items: [for (var level = 1; level <= 19; level++)
              DropdownMenuItem(value: level, child: Text('VIP $level'))],
            onChanged: _busy || !ready ? null : (level) => setState(() => _level = level),
          ),
          const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy || !ready || _level == null ? null : _assignCar,
                    icon: const Icon(Icons.directions_car),
                    label: const Text('حفظ الدخولية للمستوى المختار'),
                  ),
                ],
              );
            },
          ),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    ),
  );
}
