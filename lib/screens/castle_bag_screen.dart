// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/castle_bag_service.dart';

const _gold = Color(0xFFBC9351);
const _dark = Color(0xFF101B15);
const _cream = Color(0xFFF3E8CC);
const _categories = {
  'all': 'الكل',
  'resources': 'موارد',
  'war': 'حرب',
  'buffs': 'مكاسب',
  'other': 'الأخرى',
};

String _amount(int amount) =>
    '$amount'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class CastleBagScreen extends StatefulWidget {
  const CastleBagScreen({
    super.key,
    required this.tribeId,
    required this.secondary,
    this.initialShop = false,
  });

  final String tribeId;
  final bool secondary, initialShop;

  @override
  State<CastleBagScreen> createState() => _CastleBagScreenState();
}

class _CastleBagScreenState extends State<CastleBagScreen> {
  late final _service = CastleBagService(widget.tribeId, widget.secondary);
  late Future<CastleBagState> _state = _service.load();
  late bool _shop = widget.initialShop;
  late String _category = _shop ? 'resources' : 'all';
  final _pending = <(bool, String), String>{};
  bool _working = false;

  void _tab(bool shop) => setState(() {
    _shop = shop;
    _category = shop ? 'resources' : 'all';
  });

  void _refresh() => setState(() => _state = _service.load());

  Future<void> _apply(CastleBagState state, CastleBagItem item) async {
    if (_working || !state.leader || !item.usable) return;
    final buying = _shop;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(item.name),
        content: Text(
          buying
              ? 'تُضاف إلى الحقيبة مقابل ${_amount(item.price)} كونز.'
              : item.description ??
                    'يُنقل ما يتسع له مخزن القلعة، ويظل الباقي في الحقيبة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(buying ? 'شراء' : 'استخدام'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true || _working) return;
    final key = (buying, item.id);
    await _run(() async {
      final result = await _service.apply(
        buying: buying,
        item: item,
        revision: state.revision,
        requestId: _pending.putIfAbsent(key, _service.newRequestId),
      );
      _pending.remove(key);
      return buying
          ? 'أُضيف الغرض إلى الحقيبة.'
          : (result.notice ?? 'أُضيف ${_amount(result.used)} إلى مخزن القلعة.');
    });
  }

  Future<void> _run(Future<String> Function() action) async {
    setState(() => _working = true);
    String message;
    try {
      message = await action();
    } catch (error) {
      message = error is StateError ? error.message : 'تعذّر إكمال العملية.';
    }
    if (!mounted) return;
    setState(() {
      _working = false;
      _state = _service.load();
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _configure(CastleBagState state) async {
    final settings = await showDialog<Map<String, Object>>(
      context: context,
      builder: (_) => _CastleBagSettings(
        catalog: state.catalog,
        newId: _service.newRequestId,
      ),
    );
    if (!mounted || settings == null || _working) return;
    await _run(() async {
      await _service.configure(state.revision, settings);
      return 'تم حفظ الأسعار وخيارات الإظهار.';
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: _dark,
      appBar: AppBar(
        backgroundColor: const Color(0xFF23271D),
        foregroundColor: _cream,
        title: const Text('أغراض القلعة'),
        actions: [
          IconButton(
            tooltip: 'تحديث الحقيبة',
            onPressed: _working ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<CastleBagState>(
          future: _state,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: _refresh,
                  child: const Text('تعذّر تحميل الحقيبة. حاول مرة أخرى.'),
                ),
              );
            }
            final state = snapshot.data;
            if (state == null)
              return const Center(child: CircularProgressIndicator());
            final busy =
                _working || snapshot.connectionState == ConnectionState.waiting;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: _cream),
                  child: _content(state, busy),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _content(CastleBagState state, bool busy) {
    final visible = state.catalog
        .where(
          (item) =>
              (_category == 'all' || item.category == _category) &&
              (_shop ? !item.hidden : (state.owned[item.id] ?? 0) > 0),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            children: [
              if (state.isOwner)
                OutlinedButton(
                  onPressed: busy ? null : () => _configure(state),
                  child: const Text('لوحة التحكم'),
                ),
              const Spacer(),
              Flexible(
                child: Text(
                  'نحاس ${_amount(state.copper)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Chip(
                backgroundColor: const Color(0xFF16482E),
                label: Text(
                  '🪙 ${_amount(state.balance)}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: _cream),
                ),
              ),
            ],
          ),
        ),
        _tabs([
          ('أغراضي', !_shop, () => _tab(false)),
          ('المتجر', _shop, () => _tab(true)),
        ]),
        if (_shop)
          Container(
            height: 86,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF354A32), Color(0xFF2D2318)],
              ),
            ),
            child: const Row(
              children: [
                Text('🧔🏽‍♂️', style: TextStyle(fontSize: 44)),
                SizedBox(width: 12),
                Expanded(
                  child: Text('تاجر القلعة', style: TextStyle(fontSize: 20)),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              '🌾 ${_amount(state.stock['food'] ?? 0)}  '
              '🪵 ${_amount(state.stock['wood'] ?? 0)}  '
              '🪨 ${_amount(state.stock['stone'] ?? 0)}'
              '  ·  سعة المخزن ${_amount(state.capacity)}',
              textAlign: TextAlign.center,
            ),
          ),
        _tabs([
          for (final entry in _categories.entries)
            if (!_shop || entry.key != 'all')
              (
                entry.value,
                entry.key == _category,
                () => setState(() => _category = entry.key),
              ),
        ]),
        if (!_shop && state.effects.isNotEmpty) _effects(state.effects),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: _shop
              ? visible.isEmpty
                    ? const Center(child: Text('لا توجد أغراض في هذا القسم.'))
                    : GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisExtent: 128,
                              mainAxisSpacing: 7,
                              crossAxisSpacing: 7,
                            ),
                        itemCount: visible.length,
                        itemBuilder: (_, index) =>
                            _product(visible[index], state, busy),
                      )
              : GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemCount: visible.length > 35 ? visible.length : 35,
                  itemBuilder: (_, index) {
                    if (index >= visible.length) {
                      return const DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFF122822),
                          border: Border.fromBorderSide(
                            BorderSide(color: Color(0xFF2B4A3E)),
                          ),
                        ),
                      );
                    }
                    final item = visible[index];
                    final quantity = state.owned[item.id]!;
                    return Tooltip(
                      message: '${item.name} · المتبقي ${_amount(quantity)}',
                      child: InkWell(
                        onTap: !busy && state.leader && item.usable
                            ? () => _apply(state, item)
                            : null,
                        child: _itemIcon(
                          item,
                          label: '${(quantity + item.units - 1) ~/ item.units}',
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _effects(Map<String, int> active) {
    const labels = {
      'arrows': 'السهام الذهبية',
      'horn': 'بوق المعركة',
      'shackle': 'القيد الحديدي',
      'reinforcements': 'تعزيزات المسيرة',
      'shield': 'درع الحماية',
      'gather': 'مكافأة الحصاد',
      'attack': 'مكافأة الهجوم',
      'defense': 'مكافأة الدفاع',
      'antiScout': 'مضاد للتجسس',
      'camouflage': 'التمويه',
    };
    final now = DateTime.now();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in active.entries)
            if (entry.value > now.millisecondsSinceEpoch)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Chip(
                  label: Text(
                    '${labels[entry.key] ?? entry.key} · '
                    '${(entry.value - now.millisecondsSinceEpoch + 59999) ~/ 60000} د',
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _tabs(List<(String, bool, VoidCallback)> tabs) => Row(
    children: [
      for (final (label, selected, onTap) in tabs)
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF765527)
                    : const Color(0xFF242019),
                border: const Border(bottom: BorderSide(color: _gold)),
              ),
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _product(CastleBagItem item, CastleBagState state, bool busy) =>
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFF203126),
          border: Border.all(color: _gold),
        ),
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 44,
                    child: _itemIcon(item, label: item.badge),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF397139),
              ),
              onPressed: !busy && state.leader && item.usable
                  ? () => _apply(state, item)
                  : null,
              child: Text(
                item.usable ? '${_amount(item.price)} 🪙' : 'للقلعة الأولى',
                maxLines: 1,
              ),
            ),
          ],
        ),
      );

  Widget _itemIcon(CastleBagItem item, {String? label}) => Container(
    decoration: BoxDecoration(
      color: item.rare ? const Color(0xFF432158) : const Color(0xFF172D4E),
      border: Border.all(
        color: item.rare ? const Color(0xFFBC7CE2) : const Color(0xFF6B91C9),
      ),
    ),
    child: Stack(
      children: [
        Center(child: Text(item.icon, style: const TextStyle(fontSize: 25))),
        if (label != null)
          Positioned(
            bottom: 1,
            left: 3,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 10,
              ),
            ),
          ),
      ],
    ),
  );
}

class _CastleBagSettings extends StatefulWidget {
  const _CastleBagSettings({required this.catalog, required this.newId});
  final List<CastleBagItem> catalog;
  final String Function() newId;

  @override
  State<_CastleBagSettings> createState() => _CastleBagSettingsState();
}

class _CastleBagSettingsState extends State<_CastleBagSettings> {
  late final _catalog = [...widget.catalog];
  late final _prices = {
    for (final item in _catalog)
      item.id: TextEditingController(text: '${item.price}'),
  };
  late final _hidden = {for (final item in _catalog) item.id: item.hidden};
  String? _error;

  @override
  void dispose() {
    for (final controller in _prices.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final values = <String, Object>{};
    for (final item in _catalog) {
      var input = _prices[item.id]!.text.trim();
      for (var index = 0; index < 10; index++) {
        input = input.replaceAll('٠١٢٣٤٥٦٧٨٩'[index], '$index');
      }
      final price = int.tryParse(input);
      if (price == null || price < 0 || price > 1000000000) {
        setState(() => _error = 'تحقّق من سعر «${item.name}».');
        return;
      }
      values[item.id] = {
        'price': price,
        'hidden': _hidden[item.id]!,
        if (item.template case final template?) ...{
          'template': template,
          'name': item.name,
        },
      };
    }
    Navigator.pop(context, values);
  }

  Future<void> _add() async {
    final templates = widget.catalog
        .where((item) => item.template == null)
        .toList();
    if (templates.isEmpty) return;
    var template = templates.first;
    var name = '';
    final item = await showDialog<CastleBagItem>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('إضافة غرض'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<CastleBagItem>(
                initialValue: template,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'التأثير'),
                items: [
                  for (final item in templates)
                    DropdownMenuItem(
                      value: item,
                      child: Text(item.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) refresh(() => template = value);
                },
              ),
              TextField(
                maxLength: 80,
                onChanged: (value) => refresh(() => name = value.trim()),
                decoration: const InputDecoration(labelText: 'اسم الغرض'),
              ),
              if (template.description case final description?)
                Text(description),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: name.isEmpty
                  ? null
                  : () => Navigator.pop(
                      dialog,
                      CastleBagItem({
                        ...template.data,
                        'id': 'custom-${widget.newId()}',
                        'template': template.id,
                        'name': name,
                        'hidden': false,
                      }),
                    ),
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || item == null) return;
    setState(() {
      _catalog.insert(0, item);
      _prices[item.id] = TextEditingController(text: '${item.price}');
      _hidden[item.id] = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('الأسعار والإخفاء'),
    content: SizedBox(
      width: 380,
      height: 420,
      child: ListView(
        children: [
          TextButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: const Text('إضافة غرض'),
          ),
          for (final item in _catalog)
            Row(
              children: [
                Expanded(child: Text('${item.icon} ${item.name}')),
                SizedBox(
                  width: 72,
                  child: TextField(
                    controller: _prices[item.id],
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'السعر'),
                  ),
                ),
                Switch(
                  value: !_hidden[item.id]!,
                  onChanged: (visible) =>
                      setState(() => _hidden[item.id] = !visible),
                ),
              ],
            ),
        ],
      ),
    ),
    actions: [
      if (_error != null)
        Text(
          _error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, <String, Object>{}),
        child: const Text('استعادة الافتراضي'),
      ),
      FilledButton(onPressed: _save, child: const Text('حفظ')),
    ],
  );
}
