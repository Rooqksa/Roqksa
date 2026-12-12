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
  VoiceWaveCollection _collection = VoiceWaveCollection.circular;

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

  Future<void> _editPrice(int id, int? price) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _WavePriceDialog(id: id, price: price),
    );
    if (mounted && result != null) {
      await _save(id, () => _service.setPrice(id, result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = _collection.ids.toList(growable: false);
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
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: VoiceWaveCollectionPicker(
                    collection: _collection,
                    onChanged: (collection) =>
                        setState(() => _collection = collection),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    key: ValueKey(_collection),
                    itemCount: ids.length,
                    itemBuilder: (context, index) {
                      final id = ids[index];
                      final listing = VoiceWaveListing.resolve(id, listings[id]);
                      final price = listing.price;
                      final saving = _saving.contains(id);
                      return ListTile(
                        leading: VoiceWaveArt(id: id, size: 52),
                        title: Text(VoiceWaveListing.labelFor(id)),
                        subtitle: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: saving ? null : () => _editPrice(id, price),
                            child: Text(price == null ? 'تحديد السعر' : '$price كونز · تعديل'),
                          ),
                        ),
                        trailing: Tooltip(
                          message: listing.visible ? 'إخفاء الموجة' : 'إظهار الموجة',
                          child: Switch(
                            value: listing.visible,
                            onChanged: saving ? null : (value) =>
                                _save(id, () => _service.setVisible(id, value)),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _WavePriceDialog extends StatefulWidget {
  const _WavePriceDialog({required this.id, this.price});

  final int id;
  final int? price;

  @override
  State<_WavePriceDialog> createState() => _WavePriceDialogState();
}

class _WavePriceDialogState extends State<_WavePriceDialog> {
  final _form = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.price?.toString());

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _priceOf(String input) {
    var digits = input.trim();
    for (var i = 0; i < 10; i++) {
      digits = digits.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i')
          .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(digits)) return null;
    return int.tryParse(digits);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: AlertDialog(
      title: Text('سعر الموجة ${widget.id}'),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'السعر بالكونز',
            helperText: 'اكتب 0 إذا كانت الموجة مجانية.',
          ),
          validator: (value) {
            final price = _priceOf(value ?? '');
            return price == null || price > VoiceWaveCatalog.maxPrice
                ? 'أدخل مبلغًا صحيحًا من 0 إلى مليار.'
                : null;
          },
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
              Navigator.of(context).pop(_priceOf(_controller.text));
            }
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}
