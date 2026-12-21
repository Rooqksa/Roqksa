// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../services/app_safety_service.dart';

Future<void> openSafetyReport(
  BuildContext context, {
  required String targetId,
  required String targetKind,
  required String targetName,
}) => Navigator.of(context).push<void>(
  ThemedPageRoute(page: 'SubmitSafetyReport',
    builder: (_) => _SubmitSafetyReport(
      targetId: targetId,
      targetKind: targetKind,
      targetName: targetName,
    ),
  ),
);

class _SubmitSafetyReport extends StatefulWidget {
  const _SubmitSafetyReport({
    required this.targetId,
    required this.targetKind,
    required this.targetName,
  });

  final String targetId;
  final String targetKind;
  final String targetName;

  @override
  State<_SubmitSafetyReport> createState() => _SubmitSafetyReportState();
}

class _SubmitSafetyReportState extends State<_SubmitSafetyReport> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _attachments = <String, ({String name, ReportEvidence evidence})>{};
  bool _busy = false;
  String? _feedback;

  static const _photos = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };
  static const _audio = {
    'mp3': 'audio/mpeg',
    'm4a': 'audio/mp4',
    'wav': 'audio/wav',
    'ogg': 'audio/ogg',
  };

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _attach(String kind) async {
    final photo = kind == 'photo';
    final types = photo ? _photos : _audio;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(
            label: photo ? 'صورة' : 'تسجيل صوتي',
            extensions: types.keys.toList(),
            mimeTypes: types.values.toSet().toList(),
            uniformTypeIdentifiers: photo
                ? const ['public.jpeg', 'public.png', 'org.webmproject.webp']
                : const [
                    'public.mp3',
                    'public.mpeg-4-audio',
                    'com.microsoft.waveform-audio',
                    'org.xiph.ogg-audio',
                  ],
          ),
        ],
      );
      if (file == null || !mounted) return;
      final mime = types[file.name.split('.').last.toLowerCase()];
      final length = await file.length();
      if (!mounted) return;
      if (mime == null || length == 0 || length > ReportEvidence.maxBytes) {
        setState(
          () => _feedback =
              'اختر ملفًا بصيغة مدعومة وحجم لا يتجاوز 600 كيلوبايت.',
        );
        return;
      }
      final bytes = await file.readAsBytes();
      if (mounted)
        setState(
          () => _attachments[kind] = (
            name: file.name,
            evidence: ReportEvidence(bytes, mime),
          ),
        );
    } catch (_) {
      if (mounted) setState(() => _feedback = 'تعذّر فتح المرفق.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await const AppSafetyService().submitReport(
        targetId: widget.targetId,
        targetKind: widget.targetKind,
        description: _description.text.trim(),
        photo: _attachments['photo']?.evidence,
        audio: _attachments['audio']?.evidence,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم إرسال البلاغ للإدارة.')));
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted)
        setState(
          () => _feedback =
              'تعذّر إرسال البلاغ. تحقّق من الاتصال وحاول مرة أخرى.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('إرسال بلاغ')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              widget.targetName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLength: 800,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'سبب البلاغ'),
              validator: (text) =>
                  (text ?? '').trim().length < 3 ? 'اكتب سبب البلاغ.' : null,
            ),
            const Text(
              'المرفقات اختيارية. شارك الأدلة المتعلقة بالبلاغ فقط. الحد لكل ملف 600 كيلوبايت.',
            ),
            for (final (kind, title, icon) in [
              ('photo', 'إرفاق صورة', Icons.image_outlined),
              ('audio', 'إرفاق تسجيل صوتي', Icons.audio_file_outlined),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(title),
                subtitle: Text(_attachments[kind]?.name ?? ''),
                onTap: _busy ? null : () => _attach(kind),
                trailing: _attachments.containsKey(kind)
                    ? IconButton(
                        tooltip: 'إزالة المرفق',
                        icon: const Icon(Icons.close),
                        onPressed: _busy
                            ? null
                            : () => setState(() => _attachments.remove(kind)),
                      )
                    : null,
              ),
            if (_feedback case final String message) Text(message),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: const Text('إرسال البلاغ'),
            ),
          ],
        ),
      ),
    ),
  );
}

class SafetyReportsScreen extends StatefulWidget {
  const SafetyReportsScreen({super.key});

  @override
  State<SafetyReportsScreen> createState() => _SafetyReportsScreenState();
}

class _SafetyReportsScreenState extends State<SafetyReportsScreen> {
  late final _reports = const AppSafetyService().reviewQueue();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('مراجعة البلاغات')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _reports,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(
              child: Text('تعذّر تحميل البلاغات. تحقّق من الصلاحية والاتصال.'),
            );
          final reports = snapshot.data?.docs;
          if (reports == null)
            return const Center(child: CircularProgressIndicator());
          if (reports.isEmpty)
            return const Center(child: Text('لا توجد بلاغات.'));
          return ListView.builder(
            itemCount: reports.length,
            itemBuilder: (context, index) {
              final report = reports[index];
              final data = report.data();
              return ListTile(
                title: Text(
                  data['description'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(_reportStatus(data['status'])),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push<void>(
                  ThemedPageRoute(page: 'ReportDetail',
                    builder: (_) => _ReportDetail(report.reference),
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

String _reportStatus(Object? status) => switch (status) {
  'resolved' => 'تمت المراجعة',
  'dismissed' => 'مغلق',
  _ => 'بانتظار المراجعة',
};

class _ReportDetail extends StatefulWidget {
  const _ReportDetail(this.report);

  final DocumentReference<Map<String, dynamic>> report;

  @override
  State<_ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<_ReportDetail> {
  final _player = AudioPlayer();
  late final _report = widget.report.snapshots();
  ReportEvidence? _photo;
  bool _busy = false;
  String? _feedback;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted)
        setState(
          () => _feedback =
              'تعذّر إكمال الإجراء. تحقّق من الملف والصلاحية والاتصال.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _viewEvidence(String kind) => _run(() async {
    final evidence = await const AppSafetyService().readEvidence(
      widget.report.id,
      kind,
    );
    if (!mounted) return;
    if (evidence == null) throw StateError('Evidence is unavailable');
    if (kind == 'photo') {
      setState(() => _photo = evidence);
    } else {
      await _player.play(BytesSource(evidence.bytes, mimeType: evidence.mime));
    }
  });

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تفاصيل البلاغ')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _report,
        builder: (context, snapshot) {
          final data = snapshot.data?.data();
          if (snapshot.hasError || (snapshot.hasData && data == null))
            return const Center(child: Text('البلاغ غير متاح.'));
          if (data == null)
            return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(_reportStatus(data['status'])),
              SelectableText(
                '${data['targetKind'] == 'room' ? 'الغرفة' : 'الحساب'} ${data['targetId']}',
              ),
              SelectableText(data['description'] as String),
              if (data['photo'] == true)
                TextButton(
                  onPressed: _busy ? null : () => _viewEvidence('photo'),
                  child: const Text('عرض صورة الدليل'),
                ),
              if (_photo case final ReportEvidence photo)
                Image.memory(
                  photo.bytes,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      const Text('الصورة غير قابلة للعرض.'),
                ),
              if (data['audio'] == true) ...[
                TextButton(
                  onPressed: _busy ? null : () => _viewEvidence('audio'),
                  child: const Text('تشغيل التسجيل المرفق'),
                ),
                TextButton(
                  onPressed: _player.stop,
                  child: const Text('إيقاف التسجيل'),
                ),
              ],
              if (_feedback case final String message) Text(message),
              if (data['status'] == 'open')
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => const AppSafetyService().reviewReport(
                                widget.report.id,
                                resolved: true,
                              ),
                            ),
                      child: const Text('تمت المراجعة'),
                    ),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => const AppSafetyService().reviewReport(
                                widget.report.id,
                                resolved: false,
                              ),
                            ),
                      child: const Text('إغلاق البلاغ'),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    ),
  );
}
