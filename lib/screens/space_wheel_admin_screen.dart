// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/wheel_wallet_service.dart';

class SpaceWheelAdminScreen extends StatefulWidget {
  const SpaceWheelAdminScreen({super.key});

  @override
  State<SpaceWheelAdminScreen> createState() => _SpaceWheelAdminScreenState();
}

class _SpaceWheelAdminScreenState extends State<SpaceWheelAdminScreen> {
  static const _service = WheelWalletService();
  final _form = GlobalKey<FormState>();
  final _reserve = TextEditingController();
  String _loadedReserve = '';
  bool _autoConfirm = false;
  bool _loaded = false;
  bool _busy = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool save = false}) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = save
          ? await _service.saveSettings(
              autoConfirm: _autoConfirm,
              reserve: _reserve.text.trim() == _loadedReserve
                  ? null
                  : _reserve.text.trim(),
            )
          : await _service.settings();
      if (!mounted) return;
      setState(() {
        _loadedReserve = data['reserve'] as String;
        _reserve.text = _loadedReserve;
        _autoConfirm = data['autoConfirm'] == true;
        _loaded = true;
        if (save) _message = 'تم حفظ إعدادات العجلة.';
      });
    } on StateError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر الاتصال بإدارة العجلة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _reserve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('إدارة عجلة همس الخليج')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_loaded) ...[
              const Text('طريقة تثبيت الاختيار'),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('يدوي بزر')),
                  ButtonSegment(value: true, label: Text('تلقائي')),
                ],
                selected: {_autoConfirm},
                onSelectionChanged: _busy
                    ? null
                    : (selection) =>
                          setState(() => _autoConfirm = selection.single),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _reserve,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  TextInputFormatter.withFunction((oldValue, newValue) {
                    const arabic = '٠١٢٣٤٥٦٧٨٩';
                    const persian = '۰۱۲۳۴۵۶۷۸۹';
                    return newValue.copyWith(
                      text: newValue.text.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (
                        match,
                      ) {
                        final digit = match[0]!;
                        final index = arabic.indexOf(digit);
                        return (index < 0 ? persian.indexOf(digit) : index)
                            .toString();
                      }),
                    );
                  }),
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'احتياطي العجلة',
                  suffixText: 'كونز',
                ),
                validator: (value) {
                  if (value == _loadedReserve) return null;
                  final amount = int.tryParse(value ?? '');
                  return amount == null ||
                          amount < 0 ||
                          amount > 9007199254740991
                      ? 'أدخل مبلغًا صحيحًا من صفر إلى 9007199254740991.'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        if (_form.currentState!.validate()) _load(save: true);
                      },
                child: const Text('حفظ الإعدادات'),
              ),
            ] else if (!_busy)
              OutlinedButton(
                onPressed: _load,
                child: const Text('إعادة المحاولة'),
              ),
            if (_message case final message?) Text(message),
          ],
        ),
      ),
    ),
  );
}
