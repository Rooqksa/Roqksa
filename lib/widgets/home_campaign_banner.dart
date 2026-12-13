// ignore_for_file: deprecated_member_use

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

class HomeCampaignBannerControl extends StatefulWidget {
  const HomeCampaignBannerControl({super.key});

  @override
  State<HomeCampaignBannerControl> createState() => _HomeCampaignBannerControlState();
}

class _HomeCampaignBannerControlState extends State<HomeCampaignBannerControl> {
  final _url = TextEditingController();
  late final _load = _banner.get();
  bool _enabled = false;
  bool _ready = false;
  bool _saving = false;
  String? _status;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _url.text.trim();
    final uri = Uri.tryParse(value);
    if (value.length > 1800 || (value.isEmpty ? _enabled :
        uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty)) {
      setState(() => _status = 'أدخل رابط HTTPS مباشرًا للصورة.');
      return;
    }
    setState(() {
      _saving = true;
      _status = null;
    });
    try {
      await _banner.set({'imageUrl': value, 'enabled': _enabled});
      if (mounted) _status = 'تم حفظ الإعلان.';
    } catch (_) {
      if (mounted) _status = 'تعذّر حفظ الإعلان.';
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    leading: const Icon(Icons.campaign_outlined),
    title: const Text('الإعلان في الرئيسية'),
    children: [
      FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _load,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const ListTile(title: Text('تعذّر تحميل الإعلان.'));
          if (!snapshot.hasData) return const LinearProgressIndicator();
          if (!_ready) {
            final data = snapshot.data!.data();
            _url.text = data?['imageUrl'] as String? ?? '';
            _enabled = data?['enabled'] == true;
            _ready = true;
          }
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'رابط صورة الإعلان'),
                ),
                SwitchListTile(
                  title: const Text('إظهار الإعلان في الرئيسية'),
                  value: _enabled,
                  onChanged: _saving ? null : (value) => setState(() => _enabled = value),
                ),
                FilledButton(onPressed: _saving ? null : _save, child: const Text('حفظ الإعلان')),
                if (_status case final String status) Text(status),
              ],
            ),
          );
        },
      ),
    ],
  );
}
