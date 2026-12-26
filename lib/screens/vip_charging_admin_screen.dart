// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/vip_charging_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/member_name.dart';

const _service = VipChargingService();

class VipChargingAdminScreen extends StatefulWidget {
  const VipChargingAdminScreen({super.key,this.initialLevel=1});
  final int initialLevel;

  @override
  State<VipChargingAdminScreen> createState() => _VipChargingAdminScreenState();
}

class _VipChargingAdminScreenState extends State<VipChargingAdminScreen> {
  late final _config = _service.watchConfig();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Theme(
      data: BurgundyTheme.of(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('ترقية VIP بالشحن')),
        body: StreamBuilder<VipChargingConfig?>(
          stream: _config,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('تعذّر تحميل إعدادات الترقية.'));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            return _ChargingEditor(config: snapshot.data,initialLevel:widget.initialLevel);
          },
        ),
      ),
    ),
  );
}

class _ChargingEditor extends StatefulWidget {
  const _ChargingEditor({required this.config,required this.initialLevel});
  final int initialLevel;
  final VipChargingConfig? config;

  @override
  State<_ChargingEditor> createState() => _ChargingEditorState();
}

class _ChargingEditorState extends State<_ChargingEditor> {
  late final _thresholds = List.generate(VipChargingConfig.levelCount, (index) {
    final amount = widget.config?.thresholds[index];
    return TextEditingController(text: amount?.toString() ?? '');
  });
  late final _effects = widget.config?.nameEffects.toList() ??
      List.generate(VipChargingConfig.levelCount, (index) => 'effect:${index + 1}');
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in _thresholds) {
      controller.dispose();
    }
    super.dispose();
  }

  void _notice(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  int? _parseAmount(String input) => int.tryParse(input.trim().replaceAllMapped(
    RegExp('[٠-٩۰-۹]'),
    (match) {
      final code = match[0]!.codeUnitAt(0);
      return (code >= 0x06F0 ? code - 0x06F0 : code - 0x0660).toString();
    },
  ));

  Future<void> _save() async {
    final thresholds = <int>[];
    for (final controller in _thresholds) {
      final amount = _parseAmount(controller.text);
      if (amount == null || amount <= (thresholds.lastOrNull ?? 0) ||
          amount > VipChargingConfig.maxThreshold) {
        _notice('اكتب حدًا تراكميًا صالحًا لمستوى VIP ${thresholds.length + 1}.');
        return;
      }
      thresholds.add(amount);
    }
    setState(() => _busy = true);
    var saved = false;
    try {
      await _service.saveConfig(VipChargingConfig(thresholds, _effects.toList()));
      saved = true;
      await _service.syncApprovedOrders();
      if (mounted) _notice('حُفظت الألوان والحدود. تُحتسب الشحنات عند تفعيل الوضع المدفوع.');
    } catch (_) {
      if (mounted) _notice(saved
          ? 'حُفظت الإعدادات. اضغط حفظ مرة أخرى لاستكمال احتساب الشحنات السابقة.'
          : 'تعذّر حفظ الإعدادات. راجع الاتصال وصلاحية المالك.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('الحد تراكمي من طلبات الشحن المعتمدة. اجعل كل مستوى أعلى من السابق.'),
      const SizedBox(height: 12),
      for (final index in [widget.initialLevel-1,for(var i=0;i<_thresholds.length;i++) if(i!=widget.initialLevel-1)i])
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('VIP ${index + 1}', textDirection: TextDirection.ltr,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _thresholds[index],
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(prefixIcon:Icon(Icons.edit),labelText: 'مجموع الكونزات المطلوبة'),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: MemberName(
                        animatedNameStyles[_effects[index]]?.label ?? 'لون العضو المعتاد',
                        appearance: _effects[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    PopupMenuButton<String>(
                      enabled: !_busy,
                      tooltip: 'اختيار لون الاسم للمستوى ${index + 1}',
                      icon: const Icon(Icons.palette_outlined),
                      initialValue: _effects[index],
                      onSelected: (effect) => setState(() => _effects[index] = effect),
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: '', child: Text('لون العضو المعتاد')),
                        for (final entry in animatedNameStyles.entries)
                          PopupMenuItem(value: entry.key, child: Text(entry.value.label)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'جارٍ الحفظ واحتساب الشحنات…' : 'حفظ مستويات الشحن'),
      ),
    ],
  );
}
