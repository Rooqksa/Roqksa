// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/wheel_wallet_service.dart';

class SpaceWheelReserveScreen extends StatefulWidget {
  const SpaceWheelReserveScreen({super.key});

  @override
  State<SpaceWheelReserveScreen> createState() =>
      _SpaceWheelReserveScreenState();
}

class _SpaceWheelReserveScreenState extends State<SpaceWheelReserveScreen> {
  static const _wallet = WheelWalletService();
  static const _maximum = '9007199254740991';
  final _amount = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _balance;
  int? _revision;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _apply(Map<String, dynamic> data) {
    _balance = data['balance'] as String;
    _revision = data['revision'] as int;
    _amount.text = _balance!;
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await _wallet.reserveState();
      if (mounted) setState(() => _apply(data));
    } on StateError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذّر تحميل الاحتياطي.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final revision = _revision;
    if (_busy || revision == null || !(_form.currentState?.validate() ?? false))
      return;
    final value = BigInt.parse(_amount.text).toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('تأكيد تعديل الاحتياطي'),
        content: Text(
          'سيصبح احتياطي العجلة $value كونز. تُستخدم القيمة عند السحب التالي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('تأكيد الحفظ'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await _wallet.setReserve(value, revision);
      if (!mounted) return;
      setState(() => _apply(data));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم حفظ احتياطي العجلة.')));
    } on StateError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () =>
              _message = 'تعذّر حفظ الاحتياطي. حدّث القيمة قبل إعادة المحاولة.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('احتياطي العجلة')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                leading: const Icon(Icons.savings_outlined),
                title: const Text('احتياطي الجوائز الحالي'),
                subtitle: _balance == null
                    ? null
                    : Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          _balance!,
                          textDirection: TextDirection.ltr,
                        ),
                      ),
                trailing: IconButton(
                  onPressed: _busy ? null : _load,
                  tooltip: 'تحديث الاحتياطي',
                  icon: const Icon(Icons.refresh),
                ),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    _message!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_revision != null)
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _amount,
                        enabled: !_busy,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'الاحتياطي الجديد بالكونز',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final amount = BigInt.tryParse(value ?? '');
                          if (amount == null ||
                              amount < BigInt.zero ||
                              amount > BigInt.parse(_maximum)) {
                            return 'أدخل رقمًا صحيحًا بين 0 و$_maximum.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _busy ? null : _save,
                        child: const Text('حفظ الاحتياطي'),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'يُستخدم المبلغ في السحب التالي، ثم يتغير مع صافي نتائج الجولات.',
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
