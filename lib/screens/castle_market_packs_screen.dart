// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/castle_market_pack_service.dart';
import '../services/tribe_world_service.dart';
import '../services/wheel_wallet_service.dart';
import '../widgets/castle_recharge_view.dart';
import 'coin_store_screen.dart';
import 'mic_subscription_screen.dart';
import 'tribe_city_sections.dart';

class CastleMarketPacksScreen extends StatefulWidget {
  const CastleMarketPacksScreen.admin({super.key})
    : tribeId = null,
      secondary = false,
      canBuy = false,
      transferOnly = false;

  const CastleMarketPacksScreen.market({
    super.key,
    required this.tribeId,
    required this.secondary,
    required this.canBuy,
    this.transferOnly = false,
  });

  final String? tribeId;
  final bool secondary;
  final bool canBuy;
  final bool transferOnly;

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
  bool get _recharge => !_admin && !widget.transferOnly;
  late final _owner = FirebaseAuth.instance.currentUser?.getIdTokenResult();
  late Future<Map<String, dynamic>> _wallet = const WheelWalletService().state();

  void _openWallet() async {
    await Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'CoinStoreScreen',
        builder: (_) => CoinStoreScreen(walletUid: FirebaseAuth.instance.currentUser?.uid),
      ),
    );
    if (mounted) setState(() => _wallet = const WheelWalletService().state());
  }

  void _openSubscriptions() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    Navigator.of(context).push<void>(ThemedPageRoute(page: 'SubscriptionOptionsScreen',
      builder: (_) => SubscriptionOptionsScreen(uid: uid),
    ));
  }

  void _showRechargeHelp() => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('المساعدة في مركز الشحن'),
      content: const Text(
        'تُضاف باقات القلعة إلى مخزون القلعة بعد الشراء. '
        'تقدر تراجع رصيدك وطلبات الشحن من متجر الكونز.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    ),
  );

  void _openMissions() => Navigator.of(context).push<void>(ThemedPageRoute(page: 'TribeCitySectionScreen',
    builder: (_) => TribeCitySectionScreen(
      tribeId: widget.tribeId!,
      isLeader: widget.canBuy,
      secondary: widget.secondary,
      section: CitySection.missions,
      onOpenWorld: () {},
    ),
  ));

  Widget _rechargeView(CastlePackCatalog catalog) => FutureBuilder<IdTokenResult>(
    future: _owner,
    builder: (context, owner) => FutureBuilder<Map<String, dynamic>>(
      future: _wallet,
      builder: (context, wallet) => CastleRechargeView(
        packs: catalog.packs,
        balance: wallet.data?['balance'] as int?,
        onBack: () => Navigator.maybePop(context),
        onWallet: _openWallet,
        onHelp: _showRechargeHelp,
        onSubscriptions: _openSubscriptions,
        onOffers: _openWallet,
        onMissions: _openMissions,
        onInventory: _showInventory,
        onBuy: (pack, price) => _buy(catalog, pack, quotedPrice: price),
        onEdit: !_busy && owner.data?.claims?['roqksaOwner'] == true
            ? (pack) => _edit(catalog, pack)
            : null,
        canBuy: widget.canBuy,
        busy: _busy,
      ),
    ),
  );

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
    final edited = await showDialog<({CastleMarketPack pack, int position})>(
      context: context,
      builder: (_) => _PackEditor(
        pack: pack,
        id: pack?.id ?? _service.newId(),
        catalog: catalog.packs,
      ),
    );
    if (!mounted || edited == null) return;
    final replacements = catalog.packs
        .where((existing) => existing.id != edited.pack.id)
        .toList()
      ..insert(edited.position, edited.pack);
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

  Future<void> _buy(
    CastlePackCatalog catalog,
    CastleMarketPack pack, {
    int? quotedPrice,
  }) async {
    final price = quotedPrice ?? pack.priceAt(DateTime.now());
    if (!await _confirm(
      'شراء الباقة',
      'تُخصم ${pack.formatPrice(price)} وتضاف المحتويات إلى مخزون هذه القلعة.',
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
        quotedPrice: price,
      );
      _pending.remove(pack.id);
      if (mounted && _recharge) {
        setState(() => _wallet = const WheelWalletService().state());
      }
    }, 'تم الشراء وإضافة محتويات الباقة إلى مخزون الباقات.');
  }

  void _showInventory() {
    final inventory = _service.inventory(widget.tribeId!, widget.secondary);
    final castle = widget.secondary ? null : const TribeWorldService().castle(widget.tribeId!);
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
                return StreamBuilder<WorldCastle?>(
                  stream: castle,
                  builder: (context, marker) {
                    if (marker.hasError) return const Center(child: Text('تعذّر تحميل رصيد بطاقات النقل.'));
                    final remaining = totals['exactTp']! - (marker.data?.relocationSpent ?? 0);
                    final balance = {...totals, 'exactTp': remaining < 0 ? 0 : remaining};
                    return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'مخزون باقات القلعة',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (packs.isEmpty) const Text('مخزون الباقات فارغ.'),
                    for (final entry in castlePackQuantities.entries)
                      if (balance[entry.key]! > 0)
                        ListTile(
                          title: Text(entry.value),
                          trailing: Text('${balance[entry.key]}'),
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
      backgroundColor: _recharge ? const Color(0xFF18130F) : null,
      appBar: _recharge ? null : AppBar(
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
      body: SafeArea(top: _recharge, child: StreamBuilder<CastlePackCatalog>(
        stream: _catalog,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(child: Text('تعذّر تحميل الباقات.'));
          final catalog = snapshot.data;
          if (catalog == null)
            return const Center(child: CircularProgressIndicator());
          if (_recharge) return _rechargeView(catalog);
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
                      label: const Text('إنشاء باقة جديدة'),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _restore(catalog),
                      child: const Text('استعادة الباقات الأربع'),
                    ),
                  ],
                ),
              if (catalog.packs.isEmpty)
                const ListTile(title: Text('لا توجد باقات معروضة.')),
              if (widget.transferOnly)
                const Card(
                  child: ListTile(
                    title: Text('بطاقة نقل محدد · ٤٫١٣ ر.س'),
                    subtitle: Text('الشراء بالريال غير متاح حاليًا.'),
                  ),
                ),
              for (final pack in catalog.packs.where(
                (pack) => !widget.transferOnly || pack.quantity('exactTp') > 0,
              ))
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
                        Text(_admin ? pack.priceLabel : pack.formatPrice(pack.priceAt(DateTime.now()))),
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
      )),
    ),
  );
}

class _PackEditor extends StatefulWidget {
  const _PackEditor({
    required this.pack,
    required this.id,
    required this.catalog,
  });

  final CastleMarketPack? pack;
  final String id;
  final List<CastleMarketPack> catalog;

  @override
  State<_PackEditor> createState() => _PackEditorState();
}

class _PackEditorState extends State<_PackEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.pack?.title);
  late final _price = TextEditingController(text: widget.pack?.priceInput);
  late final _skin = TextEditingController(text: widget.pack?.skin);
  late final _discount = TextEditingController(
    text: widget.pack?.offerPercent.toString() ?? '0',
  );
  final _offerMinutes = TextEditingController();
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
  int _tab = 0;
  late final _otherPacks = widget.catalog
      .where((pack) => pack.id != widget.id)
      .toList(growable: false);
  late int _position = widget.pack == null
      ? _otherPacks.length
      : widget.catalog.indexWhere((pack) => pack.id == widget.id);

  static const _tabs = ['الأساسي', 'الموارد', 'الدروع والزينة', 'الترتيب'];
  static const _resourceKeys = ['food', 'wood', 'stone', 'speedup'];
  static const _equipmentKeys = ['shield24', 'shield8', 'exactTp', 'randomTp'];

  @override
  void dispose() {
    for (final controller in [
      _title,
      _price,
      _skin,
      _discount,
      _offerMinutes,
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

  int? get _validPrice {
    final price = _amount(_price.text, riyals: _currency == 'sar');
    return price == null || price < 1 || price > 1000000000 ? null : price;
  }

  bool _validCount(String key) {
    final quantity = _amount(_counts[key]!.text);
    return quantity != null && quantity <= 1000000000;
  }

  void _submit() {
    if (!_form.currentState!.validate()) {
      setState(() {
        _tab = _title.text.trim().isEmpty || _validPrice == null
            ? 0
            : _resourceKeys.every(_validCount) ? 2 : 1;
      });
      return;
    }
    if (_counts.values.every((c) => _amount(c.text) == 0) &&
        _skin.text.trim().isEmpty && _extras.isEmpty) {
      setState(() {
        _tab = 1;
        _error = 'أضف عنصرًا واحدًا على الأقل للباقة.';
      });
      return;
    }
    if (_extraName.text.trim().isNotEmpty || _extraQty.text.trim().isNotEmpty) {
      setState(() {
        _tab = 2;
        _error = 'اضغط «إضافة العنصر» لحفظ العنصر المكتوب، أو امسح حقليه.';
      });
      return;
    }
    final percent = _amount(_discount.text);
    final duration = _amount(_offerMinutes.text);
    final existingEnd = widget.pack?.offerEndsAt;
    final durationEntered = _offerMinutes.text.trim().isNotEmpty;
    final canKeepOffer = existingEnd != null &&
        (existingEnd > DateTime.now().millisecondsSinceEpoch ||
            widget.pack!.offerPercent == percent);
    if (percent == null || percent > 99 ||
        (percent > 0 && (durationEntered
            ? duration == null || duration < 1 || duration > 43200
            : !canKeepOffer))) {
      setState(() {
        _tab = 0;
        _error = 'أدخل نسبة من ٠ إلى ٩٩، ومدة من دقيقة إلى ٤٣٢٠٠ دقيقة للعرض الجديد.';
      });
      return;
    }
    final pack = CastleMarketPack({
      'id': widget.id,
      'title': _title.text.trim(),
      'price': _validPrice!,
      'currency': _currency,
      for (final entry in _counts.entries)
        entry.key: _amount(entry.value.text)!,
      'castleSkin': _skin.text.trim(),
      'extras': _extras,
      if (percent > 0)
        'offer': {
          'percent': percent,
          if (durationEntered) 'durationMinutes': duration
          else 'endsAt': existingEnd,
        },
    });
    Navigator.pop(context, (pack: pack, position: _position));
  }

  Widget _section(int index, List<Widget> children) => Offstage(
    offstage: _tab != index,
    child: ExcludeFocus(
      excluding: _tab != index,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );

  List<Widget> _quantityFields(List<String> keys) => [
    for (final key in keys)
      TextFormField(
        controller: _counts[key],
        decoration: InputDecoration(labelText: castlePackQuantities[key]),
        keyboardType: TextInputType.number,
        onChanged: (_) => setState(() => _error = null),
        validator: (_) => _validCount(key) ? null : 'أدخل كمية صالحة.',
      ),
  ];

  Widget _preview() {
    final chips = [
      for (final entry in castlePackQuantities.entries)
        if ((_amount(_counts[entry.key]!.text) ?? 0) > 0)
          Chip(label: Text('${entry.value} ${_amount(_counts[entry.key]!.text)}')),
      if (_skin.text.trim().isNotEmpty) Chip(label: Text(_skin.text.trim())),
      for (final (index, extra) in _extras.indexed)
        InputChip(
          label: Text('${extra['name']} ${extra['qty']}'),
          onDeleted: () => setState(() => _extras.removeAt(index)),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('معاينة محتويات الباقة', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (chips.isEmpty) const Text('لا توجد عناصر مضافة بعد.')
        else Wrap(spacing: 6, runSpacing: 4, children: chips),
      ],
    );
  }

  Widget _order() {
    final draftOrder = <CastleMarketPack?>[..._otherPacks]..insert(_position, null);
    final suffix = _position == 0 ? ' (الأعلى)'
        : _position == _otherPacks.length ? ' (الأخير)' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('ترتيب الباقة في السوق', style: Theme.of(context).textTheme.titleSmall),
        Row(
          children: [
            Expanded(child: Text('الترتيب الحالي: #${_position + 1}$suffix')),
            IconButton(
              tooltip: 'تقديم الباقة',
              onPressed: _position > 0 ? () => setState(() => _position--) : null,
              icon: const Icon(Icons.arrow_upward),
            ),
            IconButton(
              tooltip: 'تأخير الباقة',
              onPressed: _position < _otherPacks.length ? () => setState(() => _position++) : null,
              icon: const Icon(Icons.arrow_downward),
            ),
          ],
        ),
        for (final (index, pack) in draftOrder.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            selected: pack == null,
            leading: Text('#${index + 1}'),
            title: Text(pack?.title ?? (_title.text.trim().isEmpty ? 'باقة جديدة' : _title.text.trim())),
            subtitle: pack == null ? const Text('الباقة قيد التعديل') : Text(pack.priceLabel),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    backgroundColor: const Color(0xFF1A1528),
    title: Text(widget.pack == null ? 'إنشاء باقة جديدة' : 'تعديل الباقة'),
    content: SizedBox(
      width: 380,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final (index, title) in _tabs.indexed)
                  ChoiceChip(
                    label: Text(title),
                    selected: _tab == index,
                    selectedColor: const Color(0xFF16394A),
                    backgroundColor: const Color(0xFF1B162A),
                    labelStyle: TextStyle(
                      color: _tab == index ? const Color(0xFF67E8F9) : const Color(0xFFCBD5E1),
                    ),
                    side: BorderSide(
                      color: _tab == index ? const Color(0xFF22D3EE) : const Color(0xFF352B52),
                    ),
                    onSelected: (_) {
                      FocusScope.of(context).unfocus();
                      setState(() => _tab = index);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _section(0, [
              TextFormField(
                controller: _title,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'اسم الباقة'),
                validator: (value) => (value ?? '').trim().isEmpty ? 'أدخل اسمًا.' : null,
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
                keyboardType: TextInputType.numberWithOptions(decimal: _currency == 'sar'),
                validator: (_) => _validPrice == null ? 'أدخل سعرًا صالحًا.' : null,
              ),
              TextField(
                controller: _discount,
                onChanged: (_) => setState(() => _error = null),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'نسبة الخصم ٪',
                  helperText: 'اكتب ٠ لإيقاف العرض.',
                ),
              ),
              TextField(
                controller: _offerMinutes,
                onChanged: (_) => setState(() => _error = null),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'مدة العرض بالدقائق',
                  helperText: '١٤٤٠ دقيقة = يوم. اتركها فارغة للإبقاء على الموعد.',
                  helperMaxLines: 2,
                ),
              ),
            ]),
            _section(1, _quantityFields(_resourceKeys)),
            _section(2, [
              ..._quantityFields(_equipmentKeys),
              TextField(
                controller: _skin,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'زينة القلعة'),
                onChanged: (_) => setState(() => _error = null),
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
                onPressed: _extras.length >= 12 ? null : () {
                  final name = _extraName.text.trim();
                  final qty = _extraQty.text.trim();
                  if (name.isEmpty) {
                    setState(() => _error = 'اكتب اسم العنصر أولًا.');
                    return;
                  }
                  setState(() {
                    _extras.add({'name': name, 'qty': qty.isEmpty ? '1' : qty});
                    _extraName.clear();
                    _extraQty.clear();
                    _error = null;
                  });
                },
              ),
            ]),
            _section(3, [_order()]),
            const Divider(height: 26),
            _preview(),
            if (_error case final message?)
              Text(message, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
      FilledButton(
        onPressed: _submit,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFFBBF24),
          foregroundColor: const Color(0xFF14111F),
        ),
        child: const Text('حفظ الباقة في سوق القلعة'),
      ),
    ],
  );
}
