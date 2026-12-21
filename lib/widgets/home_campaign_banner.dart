// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/room_photo.dart';
import 'page_colors.dart';

const _maxQuantity = 1000000000;
const _quantityLabels = {
  'supportCoins': 'الدعم المطلوب بالكونز',
  'frames': 'عدد الإطارات',
  'coins': 'عدد الكونزات المقدّمة',
  'boxes': 'عدد صناديق الحظ',
};

DocumentReference<Map<String, dynamic>> get _banner =>
    FirebaseFirestore.instance.doc('appConfig/homeBanner');

class _Campaign {
  _Campaign(Map<String, dynamic>? data)
    : enabled = data?['enabled'] == true,
      title = data?['title'] as String? ?? '',
      description = data?['description'] as String? ?? '',
      imageUrl = data?['imageUrl'] as String? ?? '',
      image = (data?['imageBytes'] as Blob?)?.bytes,
      quantities = {
        for (final key in _quantityLabels.keys) key: data?[key] as int? ?? 0,
      };

  final bool enabled;
  final String title, description, imageUrl;
  final Uint8List? image;
  final Map<String, int> quantities;

  bool get hasImage => image != null || imageUrl.isNotEmpty;
  bool get isOffer => title.isNotEmpty || image != null;

  Widget artwork({required Widget fallback}) {
    if (image case final bytes?) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}

void _openEditor(BuildContext context) => Navigator.of(context).push<void>(
  ThemedPageRoute(
    page: 'HomeCampaignBannerEditor',
    builder: (_) => const _HomeCampaignBannerEditor(),
  ),
);

class HomeCampaignBanner extends StatefulWidget {
  const HomeCampaignBanner({super.key, required this.fallback});

  final Widget fallback;

  @override
  State<HomeCampaignBanner> createState() => _HomeCampaignBannerState();
}

class _HomeCampaignBannerState extends State<HomeCampaignBanner> {
  late final _stream = Firebase.apps.isEmpty ? null : _banner.snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _stream,
    builder: (context, snapshot) {
      final campaign = _Campaign(snapshot.data?.data());
      final visible = campaign.enabled && campaign.hasImage;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (visible && campaign.isOffer)
            _OfferCard(campaign: campaign)
          else ...[
            widget.fallback,
            if (visible)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 3,
                    child: campaign.artwork(fallback: const SizedBox.shrink()),
                  ),
                ),
              ),
          ],
          if (PageColorsScope.of(context)?.isOwner == true)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _openEditor(context),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('صورة البطاقة والهدايا'),
              ),
            ),
        ],
      );
    },
  );
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.campaign});

  final _Campaign campaign;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push<void>(
          ThemedPageRoute(
            page: 'DiscoverCampaignGifts',
            builder: (_) => _CampaignGiftsPage(campaign: campaign),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1.65,
              child: campaign.artwork(
                fallback: Center(child: Text(campaign.title)),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.card_giftcard_outlined,
                color: colors.primary,
              ),
              title: Text(campaign.title.isEmpty ? 'الهدايا' : campaign.title),
              subtitle: const Text('عرض الهدايا وتفاصيل الدعم'),
              trailing: const Icon(Icons.chevron_left),
            ),
          ],
        ),
      ),
    );
  }
}

class _CampaignGiftsPage extends StatelessWidget {
  const _CampaignGiftsPage({required this.campaign});

  final _Campaign campaign;

  @override
  Widget build(BuildContext context) {
    final support = campaign.quantities['supportCoins'] ?? 0;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('هدايا العرض')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: AspectRatio(
                    aspectRatio: 1.65,
                    child: campaign.artwork(fallback: const SizedBox.shrink()),
                  ),
                ),
                if (campaign.title.isNotEmpty)
                  ListTile(title: Text(campaign.title)),
                if (campaign.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(campaign.description),
                  ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.volunteer_activism_outlined),
                    title: const Text('الدعم المطلوب'),
                    subtitle: Text(
                      support == 0 ? 'بدون دعم مطلوب' : '$support كونز',
                    ),
                  ),
                ),
                for (final (key, name, icon) in const [
                  ('frames', 'إطارات', Icons.filter_frames_outlined),
                  ('coins', 'كونزات', Icons.monetization_on_outlined),
                  ('boxes', 'صناديق حظ', Icons.inventory_2_outlined),
                ])
                  if ((campaign.quantities[key] ?? 0) > 0)
                    Card(
                      child: ListTile(
                        leading: Icon(icon),
                        title: Text(name),
                        trailing: Text('${campaign.quantities[key]}'),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HomeCampaignBannerControl extends StatelessWidget {
  const HomeCampaignBannerControl({super.key});

  @override
  Widget build(BuildContext context) {
    if (PageColorsScope.of(context)?.isOwner != true)
      return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.campaign_outlined),
      title: const Text('إعلان وهدايا استكشاف'),
      trailing: const Icon(Icons.chevron_left),
      onTap: () => _openEditor(context),
    );
  }
}

class _HomeCampaignBannerEditor extends StatefulWidget {
  const _HomeCampaignBannerEditor();

  @override
  State<_HomeCampaignBannerEditor> createState() =>
      _HomeCampaignBannerEditorState();
}

class _HomeCampaignBannerEditorState extends State<_HomeCampaignBannerEditor> {
  final _url = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _quantities = {
    for (final key in _quantityLabels.keys) key: TextEditingController(),
  };
  Uint8List? _image;
  bool _enabled = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in [
      _url,
      _title,
      _description,
      ..._quantities.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final campaign = _Campaign((await _banner.get()).data());
      if (!mounted) return;
      _url.text = campaign.imageUrl;
      _title.text = campaign.title;
      _description.text = campaign.description;
      for (final entry in _quantities.entries) {
        final quantity = campaign.quantities[entry.key] ?? 0;
        entry.value.text = quantity > 0 ? '$quantity' : '';
      }
      setState(() {
        _image = campaign.image;
        _enabled = campaign.enabled;
        _loading = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _loadFailed = true;
          _loading = false;
        });
    }
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final image = await pickRoomPhoto(
        targetSide: 430,
        maxOutputBytes: 768 * 1024,
        maxInputBytes: 16 * 1024 * 1024,
      );
      if (mounted && image != null)
        setState(() {
          _image = image;
          _url.clear();
        });
    } catch (_) {
      if (mounted)
        setState(() => _status = 'تعذّر تجهيز الصورة. اختر صورة أخرى أصغر.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int? _parseQuantity(String text) {
    var value = text.trim();
    const digits = ['٠١٢٣٤٥٦٧٨٩', '۰۱۲۳۴۵۶۷۸۹'];
    for (var i = 0; i < 10; i++) {
      for (final set in digits) {
        value = value.replaceAll(set[i], '$i');
      }
    }
    if (value.isEmpty) return 0;
    return int.tryParse(value);
  }

  Future<void> _save() async {
    if (_busy || PageColorsScope.of(context)?.isOwner != true) return;
    final url = _image == null ? _url.text.trim() : '';
    final uri = Uri.tryParse(url);
    if (url.isNotEmpty &&
        (url.length > 1800 ||
            uri == null ||
            uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty)) {
      setState(() => _status = 'أدخل رابط HTTPS مباشرًا للصورة.');
      return;
    }
    final title = _title.text.trim();
    if (_enabled && (_image == null && url.isEmpty || title.isEmpty)) {
      setState(() => _status = 'أضف صورة وعنوانًا لتفعيل الإعلان.');
      return;
    }
    final quantities = <String, int>{};
    for (final entry in _quantities.entries) {
      final quantity = _parseQuantity(entry.value.text);
      if (quantity == null || quantity < 0 || quantity > _maxQuantity) {
        setState(
          () =>
              _status = 'أدخل رقمًا صحيحًا في «${_quantityLabels[entry.key]}».',
        );
        return;
      }
      quantities[entry.key] = quantity;
    }
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await _banner.set({
        'enabled': _enabled,
        'imageUrl': url,
        if (_image case final image?) 'imageBytes': Blob(image),
        'title': title,
        'description': _description.text.trim(),
        ...quantities,
      });
      if (mounted) setState(() => _status = 'تم حفظ الإعلان.');
    } catch (_) {
      if (mounted) setState(() => _status = 'تعذّر حفظ الإعلان. حاول مجددًا.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (PageColorsScope.of(context)?.isOwner != true) {
      return const Scaffold(
        body: Center(child: Text('هذا الخيار للمالك فقط.')),
      );
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إعلان وهدايا استكشاف')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_loading)
                  const LinearProgressIndicator()
                else if (_loadFailed)
                  OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _loading = true;
                        _loadFailed = false;
                      });
                      _load();
                    },
                    child: const Text('تعذّر التحميل · إعادة المحاولة'),
                  )
                else ...[
                  if (_image case final image?)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 1.65,
                        child: Image.memory(image, fit: BoxFit.cover),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pick,
                    icon: const Icon(Icons.upload_outlined),
                    label: const Text('رفع صورة من الجهاز'),
                  ),
                  if (_image != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _image = null),
                      child: const Text('إزالة الصورة المرفوعة'),
                    )
                  else
                    TextField(
                      controller: _url,
                      enabled: !_busy,
                      maxLength: 1800,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'أو رابط مباشر للصورة',
                      ),
                    ),
                  TextField(
                    controller: _title,
                    enabled: !_busy,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الإعلان',
                    ),
                  ),
                  TextField(
                    controller: _description,
                    enabled: !_busy,
                    maxLength: 600,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'تفاصيل العرض وشروطه',
                    ),
                  ),
                  for (final entry in _quantities.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: entry.value,
                        enabled: !_busy,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp('[0-9٠-٩۰-۹]'),
                          ),
                          LengthLimitingTextInputFormatter(10),
                        ],
                        decoration: InputDecoration(
                          labelText: _quantityLabels[entry.key],
                        ),
                      ),
                    ),
                  SwitchListTile(
                    title: const Text('إظهار الإعلان بدل بطاقة الترحيب'),
                    value: _enabled,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _enabled = value),
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: const Text('حفظ الإعلان'),
                  ),
                  if (_status case final status?)
                    Semantics(liveRegion: true, child: Text(status)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
