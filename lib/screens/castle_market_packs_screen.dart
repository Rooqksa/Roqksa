// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/castle_market_pack_service.dart';

class CastleMarketPacksScreen extends StatefulWidget {
  const CastleMarketPacksScreen.admin({super.key})
    : tribeId = null,
      secondary = false,
      canBuy = false;

  const CastleMarketPacksScreen.market({
    super.key,
    required this.tribeId,
    required this.secondary,
    required this.canBuy,
  });

  final String? tribeId;
  final bool secondary;
  final bool canBuy;

  @override
  State<CastleMarketPacksScreen> createState() =>
      _CastleMarketPacksScreenState();
}

class _CastleMarketPacksScreenState extends State<CastleMarketPacksScreen> {
  static const _service = CastleMarketPackService();
  late final _catalog = _service.watch();
  final _pending = <String, String>{};
  bool _busy = false;
  bool get _admin => widget.tribeId == null;

  Future<void> _run(Future<void> Function() action, String success) async {
    if (!mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) _message(success);
    } catch (error) {
      if (mounted) {
        _message(
          error is StateError
              ? error.message
              : 'تعذّر إكمال العملية. حاول مرة أخرى.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<bool> _confirm(String title, String detail, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _edit(
    CastlePackCatalog catalog, [
    CastleMarketPack? pack,
  ]) async {
    final edited = await showDialog<CastleMarketPack>(
      context: context,
      builder: (_) => _PackEditor(pack: pack, id: pack?.id ?? _service.newId()),
    );
    if (!mounted || edited == null) return;
    final replacements = [
      for (final existing in catalog.packs)
        existing.id == edited.id ? edited : existing,
      if (pack == null) edited,
    ];
    await _run(
      () => _service.save(replacements, catalog.revision),
      'تم حفظ الباقة في سوق القلعة.',
    );
  }

  Future<void> _delete(CastlePackCatalog catalog, CastleMarketPack pack) async {
    if (!await _confirm(
      'حذف الباقة',
      'إزالة «${pack.title}» من المتجر؟',
      'حذف',
    ))
      return;
    await _run(
      () => _service.save(
        catalog.packs.where((p) => p.id != pack.id).toList(),
        catalog.revision,
      ),
      'حُذفت الباقة.',
    );
  }

  Future<void> _restore(CastlePackCatalog catalog) async {
    if (!await _confirm(
      'استعادة الباقات الأربع',
      'ستحل الباقات الافتراضية محل الباقات المعروضة حاليًا.',
      'استعادة',
    ))
      return;
    await _run(
      () async => _service.save(
        await CastleMarketPackService.defaults(),
        catalog.revision,
      ),
      'استُعيدت الباقات الأربع.',
    );
  }

  Future<void> _buy(CastlePackCatalog catalog, CastleMarketPack pack) async {
    if (!await _confirm(
      'شراء الباقة',
      'تُخصم ${pack.priceLabel} وتضاف المحتويات إلى مخزون هذه القلعة.',
      'شراء',
    ))
      return;
    await _run(() async {
      final order = _pending.putIfAbsent(pack.id, _service.newId);
      await _service.buy(
        pack,
        catalog.revision,
        widget.tribeId!,
        widget.secondary,
        order,
      );
      _pending.remove(pack.id);
    }, 'تم الشراء وإضافة محتويات الباقة إلى مخزون الباقات.');
  }

  void _showInventory() {
    final inventory = _service.inventory(widget.tribeId!, widget.secondary);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          top: false,
          child: FractionallySizedBox(
            heightFactor: .78,
            child: StreamBuilder<List<CastleMarketPack>>(
              stream: inventory,
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return const Center(child: Text('تعذّر تحميل المخزون.'));
                final packs = snapshot.data;
                if (packs == null)
                  return const Center(child: CircularProgressIndicator());
                final totals = {
                  for (final key in castlePackQuantities.keys)
                    key: packs.fold<int>(
                      0,
                      (sum, pack) => sum + pack.quantity(key),
                    ),
                };
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'مخزون باقات القلعة',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (packs.isEmpty) const Text('مخزون الباقات فارغ.'),
                    for (final entry in castlePackQuantities.entries)
                      if (totals[entry.key]! > 0)
                        ListTile(
                          title: Text(entry.value),
                          trailing: Text('${totals[entry.key]}'),
                        ),
                    for (final pack in packs) ...[
                      if (pack.skin.isNotEmpty)
                        ListTile(title: Text(pack.skin)),
                      for (final extra in pack.extras)
                        ListTile(
                          title: Text(extra['name'] as String),
                          trailing: Text(extra['qty'] as String),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: Text(_admin ? 'إدارة باقات القلعة' : 'باقات سوق القلعة'),
        actions: [
          if (!_admin)
            IconButton(
              tooltip: 'مخزون باقات القلعة',
              onPressed: _showInventory,
              icon: const Icon(Icons.inventory_2_outlined),
            ),
        ],
      ),
      body: StreamBuilder<CastlePackCatalog>(
        stream: _catalog,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(child: Text('تعذّر تحميل الباقات.'));
          final catalog = snapshot.data;
          if (catalog == null)
            return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_admin)
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _busy || catalog.packs.length >= 40
                          ? null
                          : () => _edit(catalog),
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة باقة'),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _restore(catalog),
                      child: const Text('استعادة الباقات الأربع'),
                    ),
                  ],
                ),
              if (catalog.packs.isEmpty)
                const ListTile(title: Text('لا توجد باقات معروضة.')),
              for (final pack in catalog.packs)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pack.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(pack.priceLabel),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final entry in castlePackQuantities.entries)
                              if (pack.quantity(entry.key) > 0)
                                Chip(
                                  label: Text(
                                    '${entry.value} ${pack.quantity(entry.key)}',
                                  ),
                                ),
                            if (pack.skin.isNotEmpty)
                              Chip(label: Text(pack.skin)),
                            for (final extra in pack.extras)
                              Chip(
                                label: Text('${extra['name']} ${extra['qty']}'),
                              ),
                          ],
                        ),
                        if (_admin)
                          Wrap(
                            children: [
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _edit(catalog, pack),
                                child: const Text('تعديل'),
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _delete(catalog, pack),
                                child: const Text('حذف'),
                              ),
                            ],
                          )
                        else if (pack.currency == 'sar')
                          const Text('الشراء بالريال غير متاح حاليًا.')
                        else
                          FilledButton(
                            onPressed: _busy || !widget.canBuy
                                ? null
                                : () => _buy(catalog, pack),
                            child: Text(
                              widget.canBuy
                                  ? 'شراء بالكونز'
                                  : 'الشراء لقائد القلعة',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _PackEditor extends StatefulWidget {
  const _PackEditor({required this.pack, required this.id});

  final CastleMarketPack? pack;
  final String id;

  @override
  State<_PackEditor> createState() => _PackEditorState();
}

class _PackEditorState extends State<_PackEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.pack?.title);
  late final _price = TextEditingController(text: widget.pack?.priceInput);
  late final _skin = TextEditingController(text: widget.pack?.skin);
  late final _counts = {
    for (final key in castlePackQuantities.keys)
      key: TextEditingController(
        text: (widget.pack?.quantity(key) ?? 0).toString(),
      ),
  };
  late final _extras = [...?widget.pack?.extras];
  final _extraName = TextEditingController();
  final _extraQty = TextEditingController();
  late String _currency = widget.pack?.currency ?? 'sar';
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _title,
      _price,
      _skin,
      _extraName,
      _extraQty,
      ..._counts.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String _digits(String value) {
    var input = value.trim().replaceAll('٫', '.');
    for (var i = 0; i < 10; i++) {
      input = input
          .replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i')
          .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
    }
    return input;
  }

  int? _amount(String value, {bool riyals = false}) {
    final input = _digits(value);
    if (!RegExp(riyals ? r'^\d{1,5}(\.\d{1,2})?$' : r'^\d{1,10}$')
        .hasMatch(input))
      return null;
    final parts = input.split('.');
    if (!riyals) return int.parse(parts.first);
    return int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (_counts.values.every((c) => _amount(c.text) == 0) &&
        _skin.text.trim().isEmpty &&
        _extras.isEmpty) {
      setState(() => _error = 'أضف عنصرًا واحدًا على الأقل للباقة.');
      return;
    }
    if (_extraName.text.trim().isNotEmpty || _extraQty.text.trim().isNotEmpty) {
      setState(
        () =>
            _error = 'اضغط «إضافة العنصر» لحفظ العنصر المكتوب، أو امسح حقليه.',
      );
      return;
    }
    Navigator.pop(
      context,
      CastleMarketPack({
        'id': widget.id,
        'title': _title.text.trim(),
        'price': _amount(_price.text, riyals: _currency == 'sar')!,
        'currency': _currency,
        for (final entry in _counts.entries)
          entry.key: _amount(entry.value.text)!,
        'castleSkin': _skin.text.trim(),
        'extras': _extras,
      }),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.pack == null ? 'إضافة باقة' : 'تعديل الباقة'),
    content: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _title,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'اسم الباقة'),
            validator: (value) =>
                (value ?? '').trim().isEmpty ? 'أدخل اسمًا.' : null,
          ),
          DropdownButtonFormField<String>(
            initialValue: _currency,
            decoration: const InputDecoration(labelText: 'العملة'),
            items: const [
              DropdownMenuItem(value: 'sar', child: Text('ريال سعودي')),
              DropdownMenuItem(value: 'coins', child: Text('كونز')),
            ],
            onChanged: (value) {
              if (value != null && value != _currency) {
                setState(() {
                  _currency = value;
                  _price.clear();
                });
              }
            },
          ),
          TextFormField(
            controller: _price,
            decoration: const InputDecoration(labelText: 'السعر'),
            keyboardType: TextInputType.numberWithOptions(
              decimal: _currency == 'sar',
            ),
            validator: (value) {
              final price = _amount(value ?? '', riyals: _currency == 'sar');
              return price == null || price < 1 || price > 1000000000
                  ? 'أدخل سعرًا صالحًا.'
                  : null;
            },
          ),
          for (final entry in castlePackQuantities.entries)
            TextFormField(
              controller: _counts[entry.key],
              decoration: InputDecoration(labelText: entry.value),
              keyboardType: TextInputType.number,
              validator: (value) {
                final n = _amount(value ?? '');
                return n == null || n > 1000000000 ? 'أدخل كمية صالحة.' : null;
              },
            ),
          TextField(
            controller: _skin,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'زينة القلعة'),
          ),
          TextField(
            controller: _extraName,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'اسم العنصر الإضافي'),
          ),
          TextField(
            controller: _extraQty,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'كمية العنصر أو مدته'),
          ),
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('إضافة العنصر'),
            onPressed: _extras.length >= 12
                ? null
                : () {
                    final name = _extraName.text.trim();
                    final qty = _extraQty.text.trim();
                    if (name.isEmpty) {
                      setState(() => _error = 'اكتب اسم العنصر أولًا.');
                      return;
                    }
                    setState(() {
                      _extras.add({
                        'name': name,
                        'qty': qty.isEmpty ? '1' : qty,
                      });
                      _extraName.clear();
                      _extraQty.clear();
                      _error = null;
                    });
                  },
          ),
          Wrap(
            spacing: 4,
            children: [
              for (final (index, extra) in _extras.indexed)
                InputChip(
                  label: Text('${extra['name']} ${extra['qty']}'),
                  onDeleted: () => setState(() => _extras.removeAt(index)),
                ),
            ],
          ),
          if (_error case final message?)
            Text(
              message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(onPressed: _submit, child: const Text('حفظ الباقة')),
    ],
  );
}
