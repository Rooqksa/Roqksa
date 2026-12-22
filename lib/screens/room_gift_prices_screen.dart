// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/room_gift_catalog.dart';
import '../services/room_gift_service.dart';
import '../widgets/room_gift_art.dart';
import 'svga_pack_admin_screen.dart';

class RoomGiftPricesScreen extends StatefulWidget {
  const RoomGiftPricesScreen({super.key});

  @override
  State<RoomGiftPricesScreen> createState() => _RoomGiftPricesScreenState();
}

class _RoomGiftPricesScreenState extends State<RoomGiftPricesScreen> {
  final _catalog = const RoomGiftCatalog();
  late final _prices = _catalog.prices();
  bool _saving = false;
  String _query = '';

  Future<void> _edit(RoomGiftDesign gift, int? current) async {
    final controller = TextEditingController(text: current?.toString());
    final form = GlobalKey<FormState>();
    int? parse(String value) {
      const numbers = '٠١٢٣٤٥٦٧٨٩';
      const persian = '۰۱۲۳۴۵۶۷۸۹';
      for (var i = 0; i < numbers.length; i++) {
        value = value.replaceAll(numbers[i], '$i').replaceAll(persian[i], '$i');
      }
      final number = int.tryParse(value.trim());
      return number != null && number >= 0 && number <= 1000000000
          ? number
          : null;
    }

    final price = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(gift.name),
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'السعر بالكونز',
              helperText: '٠ يجعل الهدية مجانية',
            ),
            validator: (value) =>
                parse(value ?? '') == null ? 'أدخل سعرًا صالحًا.' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState?.validate() == true) {
                Navigator.pop(context, parse(controller.text));
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || price == null) return;
    setState(() => _saving = true);
    String notice;
    try {
      await _catalog.setPrice(gift.id, price);
      notice = 'تم حفظ السعر.';
    } catch (error) {
      notice = error is StateError ? '${error.message}' : 'تعذر حفظ السعر.';
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('أسعار هدايا الرومات')),
      body: StreamBuilder<Map<int, int>>(
        stream: _prices,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(child: Text('تعذر تحميل الأسعار.'));
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final prices = snapshot.data!;
          final gifts = RoomGiftDesign.gifts.where(
            (gift) => gift.name.toLowerCase().contains(_query) ||
                gift.id.toString() == _query,
          ).toList();
          return ListView.builder(
            itemCount: gifts.isEmpty ? 2 : gifts.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(children: [
                  ListTile(title: const Text('استيراد هدايا SVGA الأصلية'),
                    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                      builder: (_) => const SvgaPackAdminScreen(),
                    )),
                  ),
                  Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'اسم الهدية أو رقمها',
                    ),
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                  ),
                )]);
              }
              if (gifts.isEmpty) {
                return const ListTile(title: Text('ما فيه هدية تطابق البحث.'));
              }
              final gift = gifts[index - 1];
              final price = prices[gift.id];
              return ListTile(
                leading: RoomGiftArt(design: gift, size: 44),
                title: Text(gift.name),
                subtitle: Text(
                  price == null
                      ? 'السعر قيد التحديد'
                      : price == 0
                      ? 'مجانية'
                      : '$price كونز',
                ),
                trailing: IconButton(
                  tooltip: 'تعديل سعر ${gift.name}',
                  onPressed: _saving ? null : () => _edit(gift, price),
                  icon: const Icon(Icons.edit_outlined),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}
