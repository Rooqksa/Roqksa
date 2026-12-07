// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/profile_photo_service.dart';

class ProfilePhotoAdminScreen extends StatefulWidget {
  const ProfilePhotoAdminScreen({super.key});

  @override
  State<ProfilePhotoAdminScreen> createState() => _ProfilePhotoAdminScreenState();
}

class _ProfilePhotoAdminScreenState extends State<ProfilePhotoAdminScreen> {
  static const _service = ProfilePhotoService();
  late final _policy = _service.watchPolicy();
  final _price = TextEditingController();
  bool? _paid;
  bool _saving = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _save(bool paid) async {
    var input = _price.text.trim();
    for (var i = 0; i < 10; i++) {
      input = input.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i')
          .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
    }
    final price = int.tryParse(input);
    if (price == null || price < 1 || price > ProfilePhotoPolicy.maxPrice) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل سعرًا صحيحًا من ١ إلى مليار كونز.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.setPolicy(ProfilePhotoPolicy(paid: paid, price: price));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ إعدادات صور الحساب.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ الإعدادات.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('إدارة صور الحساب')),
      body: StreamBuilder<ProfilePhotoPolicy>(
        stream: _policy,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذّر تحميل إعدادات الصور.'));
          }
          final policy = snapshot.data;
          if (policy == null) return const Center(child: CircularProgressIndicator());
          if (_paid == null) {
            _paid = policy.paid;
            _price.text = policy.price.toString();
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const ListTile(title: Text('الصور العادية'), subtitle: Text('مجانية')),
              SwitchListTile(
                title: const Text('اشتراك الصور المتحركة'),
                subtitle: Text(_paid! ? 'مدفوع بالكونز لمدة ٣٠ يوم' : 'مجانية'),
                value: _paid!,
                onChanged: _saving ? null : (value) => setState(() => _paid = value),
              ),
              TextField(
                controller: _price,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'سعر الاشتراك بالكونز'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : () => _save(_paid!),
                child: const Text('حفظ الإعدادات'),
              ),
            ],
          );
        },
      ),
    ),
  );
}
