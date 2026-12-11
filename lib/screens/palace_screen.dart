// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/palace_service.dart';

const _palace = PalaceService();
const _giftLabels = {
  'coins': 'كونز لكل عضو فائز',
  'food': 'قمح لخزينة التحالف',
  'wood': 'خشب لخزينة التحالف',
  'stone': 'حجر لخزينة التحالف',
};

void _message(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

String _error(Object error) =>
    error is StateError ? error.message : 'تعذّر إتمام العملية.';

class PalaceAdminScreen extends StatefulWidget {
  const PalaceAdminScreen({super.key, required this.gifts});
  final bool gifts;

  @override
  State<PalaceAdminScreen> createState() => _PalaceAdminScreenState();
}

class _PalaceAdminScreenState extends State<PalaceAdminScreen> {
  final _settings = _palace.settings();
  final _fields = {
    for (final key in _giftLabels.keys) key: TextEditingController(),
  };
  bool _loaded = false;
  bool _medal = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save(String action, Map<String, dynamic> input) async {
    setState(() => _busy = true);
    try {
      await _palace.call(action, input);
      if (mounted) _message(context, 'تم الحفظ.');
    } catch (error) {
      if (mounted) _message(context, _error(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _saveGifts() {
    final gifts = <String, dynamic>{'medal': _medal};
    for (final field in _fields.entries) {
      const digits = '٠١٢٣٤٥٦٧٨٩';
      final text = field.value.text.replaceAllMapped(
        RegExp('[٠-٩]'),
        (match) => digits.indexOf(match[0]!).toString(),
      );
      final value = int.tryParse(text);
      if (value == null || value < 0 || value > 1000000000) {
        _message(context, 'اكتب كمية صحيحة. اكتب صفرًا لإلغاء الهدية.');
        return;
      }
      gifts[field.key] = value;
    }
    unawaited(_save('gifts', {'gifts': gifts}));
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.gifts ? 'هدايا القصر' : 'تحكم في القصر'),
      ),
      body: StreamBuilder<PalaceSettings>(
        stream: _settings,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذّر تحميل إعدادات القصر.'));
          }
          final settings = snapshot.data;
          if (settings == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_loaded && widget.gifts) {
            for (final field in _fields.entries) {
              field.value.text = '${settings.gifts[field.key] ?? 0}';
            }
            _medal = settings.gifts['medal'] == true;
            _loaded = true;
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!widget.gifts)
                SwitchListTile(
                  title: const Text('تفعيل الهجوم على القصر والأبراج'),
                  subtitle: Text(settings.enabled ? 'مفعّل' : 'غير مفعّل'),
                  value: settings.enabled,
                  onChanged: _busy
                      ? null
                      : (enabled) => _save('control', {'enabled': enabled}),
                )
              else ...[
                for (final field in _fields.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: field.value,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')),
                      ],
                      decoration: InputDecoration(
                        labelText: _giftLabels[field.key],
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                SwitchListTile(
                  title: const Text('وسام القصر لكل عضو فائز'),
                  contentPadding: EdgeInsets.zero,
                  value: _medal,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _medal = value),
                ),
                FilledButton(
                  onPressed: _busy ? null : _saveGifts,
                  child: const Text('حفظ هدايا القصر'),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class PalaceSiteSheet extends StatefulWidget {
  const PalaceSiteSheet({
    super.key,
    required this.site,
    required this.canCommand,
  });

  final PalaceSite site;
  final bool canCommand;

  @override
  State<PalaceSiteSheet> createState() => _PalaceSiteSheetState();
}

class _PalaceSiteSheetState extends State<PalaceSiteSheet> {
  final _settings = _palace.settings();
  final _objectives = _palace.objectives();
  late final Timer _timer;
  late Future<Map<String, dynamic>> _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.site == PalaceSite.palace) _status = _palace.call('status');
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _act(String action) async {
    setState(() => _busy = true);
    try {
      final result = await _palace.call(action, {'site': widget.site.name});
      if (!mounted) return;
      _message(
        context,
        action == 'claim'
            ? 'وصلت الموارد إلى مخزون قلعتك.'
            : result['alreadyEntered'] == true
            ? 'تحالفك مشارك في الجولة.'
            : 'دخل تحالفك المنافسة.',
      );
      if (action == 'claim') _status = _palace.call('status');
    } catch (error) {
      if (mounted) _message(context, _error(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: SafeArea(
      child: StreamBuilder<PalaceSettings>(
        stream: _settings,
        builder: (context, config) => StreamBuilder<Map<String, PalaceOccupation>>(
          stream: _objectives,
          builder: (context, sites) {
            if (config.hasError || sites.hasError) {
              return const Center(child: Text('تعذّر تحميل حالة القصر.'));
            }
            final settings = config.data;
            if (settings == null || !sites.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final site = sites.data?[widget.site.name];
            final now = DateTime.now();
            final owner = site?.ownerAt(now);
            final contested = site?.isContestedBy(settings) == true;
            final wait = contested
                ? site!.closesAt!.difference(now).inSeconds
                : 0;
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                Text(
                  widget.site.label,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'مدة السيطرة ${widget.site.days == 3 ? '٣ أيام' : 'يوم واحد'}',
                ),
                if (owner != null)
                  Text(
                    'يسيطر عليه $owner حتى ${MaterialLocalizations.of(context).formatMediumDate(site!.heldUntil!)}',
                  )
                else if (contested)
                  Text(
                    wait > 0
                        ? 'المتصدر ${site!.leading ?? '—'} · باقي $wait ثانية'
                        : 'جاري حسم نتيجة الجولة',
                  )
                else
                  const Text('الموقع متاح للمنافسة'),
                const SizedBox(height: 12),
                if (!settings.enabled)
                  const Text('الهجوم موقوف من المالك.')
                else if (widget.canCommand && owner == null)
                  FilledButton(
                    onPressed: _busy || (contested && wait <= 0)
                        ? null
                        : () => _act('attack'),
                    child: const Text('الهجوم'),
                  )
                else if (!widget.canCommand)
                  const Text('الهجوم متاح لقائد التحالف.'),
                if (widget.site == PalaceSite.palace) ...[
                  const Divider(),
                  Text(
                    'هدايا القصر',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final gift in _giftLabels.entries)
                    if ((settings.gifts[gift.key] as int? ?? 0) > 0)
                      Text('${gift.value} · ${settings.gifts[gift.key]}'),
                  if (settings.gifts['medal'] == true) const Text('وسام القصر'),
                  FutureBuilder<Map<String, dynamic>>(
                    future: _status,
                    builder: (context, result) {
                      final medals = result.data?['medals'] as int? ?? 0;
                      final stock =
                          result.data?['prizeStock'] as Map? ?? const {};
                      final pending = stock.values.any(
                        (value) => value is num && value > 0,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (medals > 0) Text('أوسمة القصر عندك · $medals'),
                          if (pending) ...[
                            for (final key in ['food', 'wood', 'stone'])
                              if ((stock[key] as int? ?? 0) > 0)
                                Text(
                                  '${_giftLabels[key]} بانتظار الاستلام · ${stock[key]}',
                                ),
                            if (widget.canCommand)
                              OutlinedButton(
                                onPressed: _busy ? null : () => _act('claim'),
                                child: const Text('استلام الموارد للمخزون'),
                              ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}
