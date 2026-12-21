// ignore_for_file: deprecated_member_use

import 'page_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

DocumentReference<Map<String, dynamic>> get _banner =>
    FirebaseFirestore.instance.doc('appConfig/homeBanner');

class HomeCampaignBanner extends StatefulWidget {
  const HomeCampaignBanner({super.key});

  @override
  State<HomeCampaignBanner> createState() => _HomeCampaignBannerState();
}

class _HomeCampaignBannerState extends State<HomeCampaignBanner> {
  late final _stream = Firebase.apps.isEmpty ? null : _banner.snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _stream,
    builder: (context, snapshot) {
      final data = snapshot.data?.data();
      final url = data?['imageUrl'];
      if (data?['enabled'] != true || url is! String) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 3,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              semanticLabel: 'إعلان همس الخليج',
              errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
            ),
          ),
        ),
      );
    },
  );
}

class HomeCampaignBannerControl extends StatelessWidget {
  const HomeCampaignBannerControl({super.key});

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.campaign_outlined),
    title: const Text('الإعلان في الرئيسية'),
    subtitle: const Text('تعديل صورة الإعلان وإظهارها للأعضاء'),
    trailing: const Icon(Icons.chevron_left),
    onTap: () => Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'HomeCampaignBannerEditor',builder: (_) => const _HomeCampaignBannerEditor()),
    ),
  );
}

class _HomeCampaignBannerEditor extends StatefulWidget {
  const _HomeCampaignBannerEditor();

  @override
  State<_HomeCampaignBannerEditor> createState() =>
      _HomeCampaignBannerEditorState();
}

class _HomeCampaignBannerEditorState extends State<_HomeCampaignBannerEditor> {
  final _url = TextEditingController();
  bool _enabled = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = (await _banner.get()).data();
      if (!mounted) return;
      _url.text = data?['imageUrl']?.toString() ?? '';
      setState(() {
        _enabled = data?['enabled'] == true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final value = _url.text.trim();
    final uri = Uri.tryParse(value);
    final validUrl = uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
    if (value.length > 1800 || (value.isEmpty ? _enabled : !validUrl)) {
      setState(() => _status = 'أدخل رابط HTTPS مباشرًا للصورة.');
      return;
    }

    setState(() {
      _saving = true;
      _status = null;
    });

    String message;
    try {
      await _banner.set({'imageUrl': value, 'enabled': _enabled});
      message = 'تم حفظ الإعلان.';
    } catch (_) {
      message = 'تعذّر حفظ الإعلان. حاول مجددًا.';
    }

    if (!mounted) return;
    setState(() {
      _status = message;
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('الإعلان في الرئيسية')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_loading) ...[
                const ListTile(title: Text('جارٍ تحميل إعدادات الإعلان…')),
                const SizedBox(height: 4, child: LinearProgressIndicator()),
              ] else if (_loadFailed) ...[
                const ListTile(title: Text('تعذّر تحميل إعدادات الإعلان.')),
                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _loadFailed = false;
                      _loading = true;
                    });
                    _load();
                  },
                  child: const Text('إعادة المحاولة'),
                ),
              ] else ...[
                TextField(
                  controller: _url,
                  enabled: !_saving,
                  keyboardType: TextInputType.url,
                  textDirection: TextDirection.ltr,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'رابط صورة الإعلان',
                    helperText: 'أدخل رابط HTTPS مباشرًا للصورة.',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إظهار الإعلان في الرئيسية'),
                  value: _enabled,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _enabled = value),
                ),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ الإعلان'),
                ),
                if (_status case final String status)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(liveRegion: true, child: Text(status)),
                  ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
