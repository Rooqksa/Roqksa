// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../services/friends_service.dart';
import '../services/private_cp_frame_service.dart';

class PrivateCpFrameAdminScreen extends StatefulWidget {
  const PrivateCpFrameAdminScreen({super.key});

  @override
  State<PrivateCpFrameAdminScreen> createState() =>
      _PrivateCpFrameAdminScreenState();
}

class _PrivateCpFrameAdminScreenState extends State<PrivateCpFrameAdminScreen> {
  static const _service = PrivateCpFrameService();
  late final _artwork = _service.watchArtwork();
  final _memberId = TextEditingController();
  final _customDays = TextEditingController();
  int _durationChoice = 7;
  bool _busy = false;

  String get _durationLabel => switch (_durationChoice) {
        0 => 'مدى الحياة',
        7 => '٧ أيام',
        30 => '٣٠ يومًا',
        _ => '${_customDays.text.trim()} يومًا',
      };

  Future<void> _perform(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on FormatException {
      message = 'اختر ملف إطار WebP بحجم ٨٥٠ كيلوبايت أو أقل.';
    } catch (_) {
      message = 'تعذّر إكمال العملية. تحقق من المعرّف وصلاحية المالك.';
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

  Future<String?> _upload() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'WebP',
          extensions: ['webp'],
          uniformTypeIdentifiers: ['public.image'],
          mimeTypes: ['image/webp'],
        ),
      ],
    );
    if (file == null || !mounted) return null;
    if (await file.length() > PrivateCpFrameService.maxBytes) {
      throw const FormatException('WebP');
    }
    final bytes = await file.readAsBytes();
    if (!mounted) return null;
    await _service.upload(bytes);
    return 'تم حفظ الإطار الخاص.';
  }

  Future<String?> _grant() async {
    final memberId = _memberId.text.trim();
    if (memberId.isEmpty) return 'اكتب معرّف العضو.';
    final days = _durationChoice == -1
        ? int.tryParse(_customDays.text
            .trim()
            .replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
            final code = match[0]!.codeUnitAt(0);
            return (code >= 0x06f0 ? code - 0x06f0 : code - 0x0660).toString();
          }))
        : _durationChoice;
    if (_durationChoice == -1 &&
        (days == null ||
            days < 1 ||
            days > PrivateCpFrameService.maxDurationDays)) {
      return 'اكتب عدد الأيام من ١ إلى ٣٦٥٠.';
    }
    final durationLabel = _durationLabel;
    final target = await FriendsService().findByMemberId(memberId);
    if (!mounted) return null;
    final uid = target['uid'] as String;
    final name = target['displayName'] as String? ?? memberId;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إهداء إطار CP ٣٣'),
        content:
            Text('تأكيد إرسال الإطار الخاص إلى $name لمدة $durationLabel؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إهداء'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return null;
    await _service.grant(uid, durationDays: days == 0 ? null : days);
    if (mounted) _memberId.clear();
    return 'وصل إطار CP ٣٣ إلى حساب $name.';
  }

  @override
  void dispose() {
    _memberId.dispose();
    _customDays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('هدية إطار العلاقة CP ٣٣')),
          body: StreamBuilder<Uint8List?>(
            stream: _artwork,
            builder: (context, snapshot) {
              final bytes = snapshot.data;
              final ready = bytes != null && !snapshot.hasError;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  if (bytes != null)
                    Image.memory(
                      bytes,
                      height: 215,
                      errorBuilder: (_, __, ___) =>
                          const Text('تعذّر عرض الإطار.'),
                    ),
                  if (snapshot.hasError)
                    const Text('تعذّر تحميل الإطار الخاص.'),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _perform(_upload),
                    icon: const Icon(Icons.folder_open),
                    label:
                        Text(ready ? 'تبديل ملف الإطار' : 'اختيار ملف الإطار'),
                  ),
                  const SizedBox(height: 16),
                  const Text('الهدية تظهر في حساب العضو الذي تختاره فقط.'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _memberId,
                    enabled: ready && !_busy,
                    maxLength: 24,
                    decoration: const InputDecoration(labelText: 'معرّف العضو'),
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: _durationChoice,
                    decoration: const InputDecoration(labelText: 'مدة الهدية'),
                    items: const [
                      DropdownMenuItem(value: 7, child: Text('٧ أيام')),
                      DropdownMenuItem(value: 30, child: Text('٣٠ يومًا')),
                      DropdownMenuItem(value: 0, child: Text('مدى الحياة')),
                      DropdownMenuItem(
                          value: -1, child: Text('تحديد عدد الأيام')),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) {
                            if (value != null)
                              setState(() => _durationChoice = value);
                          },
                  ),
                  if (_durationChoice == -1)
                    TextField(
                      controller: _customDays,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'عدد الأيام'),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: ready && !_busy ? () => _perform(_grant) : null,
                    icon: const Icon(Icons.card_giftcard),
                    label: const Text('إهداء الإطار يدويًا'),
                  ),
                ],
              );
            },
          ),
        ),
      );
}
