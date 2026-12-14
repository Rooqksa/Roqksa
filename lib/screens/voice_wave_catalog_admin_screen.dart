// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/voice_wave_catalog.dart';
import '../widgets/voice_wave_art.dart';

class VoiceWaveCatalogAdminScreen extends StatefulWidget {
  const VoiceWaveCatalogAdminScreen({super.key});

  @override
  State<VoiceWaveCatalogAdminScreen> createState() =>
      _VoiceWaveCatalogAdminScreenState();
}

class _VoiceWaveCatalogAdminScreenState
    extends State<VoiceWaveCatalogAdminScreen> {
  final _service = const VoiceWaveCatalog();
  late final _listings = _service.watch();
  final _saving = <int>{};

  Future<void> _save(int id, Future<void> Function() update) async {
    if (_saving.contains(id)) return;
    setState(() => _saving.add(id));
    try {
      await update();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ الموجة. حاول مرة ثانية.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(id));
    }
  }

  Future<void> _editPrices(int id, Map<VoiceWaveTerm, int> prices) async {
    final result = await showDialog<Map<VoiceWaveTerm, int>>(
      context: context,
      builder: (_) => _WavePriceDialog(id: id, prices: prices),
    );
    if (mounted && result != null) {
      await _save(id, () => _service.setPrices(id, result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = VoiceWaveCollection.animatedIds;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إدارة موجات الصوت')),
        body: StreamBuilder<Map<int, VoiceWaveListing>>(
          stream: _listings,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('تعذّر تحميل إعدادات الموجات.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final listings = snapshot.data!;
            return ListView.builder(
              itemCount: ids.length,
              itemBuilder: (context, index) {
                final id = ids[index];
                final listing = listings[id] ?? const VoiceWaveListing();
                final saving = _saving.contains(id);
                return ListTile(
                  leading: VoiceWaveArt(id: id, size: 52),
                  title: Text(VoiceWaveListing.labelFor(id)),
                  subtitle: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: saving
                          ? null
                          : () => _editPrices(id, listing.prices),
                      child: const Text('تعديل أسعار المدد'),
                    ),
                  ),
                  trailing: Tooltip(
                    message: listing.visible ? 'إخفاء الموجة' : 'إظهار الموجة',
                    child: Switch(
                      value: listing.visible,
                      onChanged: saving
                          ? null
                          : (value) =>
                                _save(id, () => _service.setVisible(id, value)),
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
}

class _WavePriceDialog extends StatefulWidget {
  const _WavePriceDialog({required this.id, required this.prices});

  final int id;
  final Map<VoiceWaveTerm, int> prices;

  @override
  State<_WavePriceDialog> createState() => _WavePriceDialogState();
}

class _WavePriceDialogState extends State<_WavePriceDialog> {
  final _form = GlobalKey<FormState>();
  late final _controllers = {
    for (final term in VoiceWaveTerm.values)
      term: TextEditingController(text: widget.prices[term]?.toString()),
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _priceOf(String input) {
    var digits = input.trim();
    for (var i = 0; i < 10; i++) {
      digits = digits
          .replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i')
          .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(digits)) return null;
    return int.tryParse(digits);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: AlertDialog(
      title: Text('أسعار ${VoiceWaveListing.labelFor(widget.id)}'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'اترك السعر فارغًا لإيقاف المدة، أو اكتب ٠ لجعلها مجانية.',
            ),
            for (final term in VoiceWaveTerm.values)
              TextFormField(
                controller: _controllers[term],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: '${term.label} بالكونز'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final price = _priceOf(value);
                  return price == null || price > VoiceWaveCatalog.maxPrice
                      ? 'أدخل مبلغًا صحيحًا من ٠ إلى مليار.'
                      : null;
                },
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.of(context).pop({
                for (final term in VoiceWaveTerm.values)
                  if (_priceOf(_controllers[term]!.text) case final price?)
                    term: price,
              });
            }
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}
