// ignore_for_file: deprecated_member_use

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/tribe_market_service.dart';
import '../services/tribe_world_service.dart';

typedef _Amounts = Map<MarketResource, int>;

const _marketRed = Color(0xFF96283E);
const _marketBlue = Color(0xFF174678);
const _service = TribeMarketService();

int? _number(String input, int min, int max) {
  const digits = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
  final text = input.trim().replaceAllMapped(
    RegExp('[٠-٩۰-۹]'),
    (match) => (digits.indexOf(match[0]!) % 10).toString(),
  );
  final value = int.tryParse(text);
  return value != null && value >= min && value <= max ? value : null;
}

Widget _numericField(TextEditingController field, String label) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: TextField(
    controller: field,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹]'))],
  ),
);

void _message(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

Future<_Amounts?> _amountsDialog(
  BuildContext context,
  String title,
  String action, {
  _Amounts? current,
}) => showDialog<_Amounts>(
  context: context,
  builder: (context) =>
      _MarketAmountsDialog(title: title, action: action, current: current),
);

class _MarketAmountsDialog extends StatefulWidget {
  const _MarketAmountsDialog({
    required this.title,
    required this.action,
    this.current,
  });

  final String title;
  final String action;
  final _Amounts? current;

  @override
  State<_MarketAmountsDialog> createState() => _MarketAmountsDialogState();
}

class _MarketAmountsDialogState extends State<_MarketAmountsDialog> {
  late final _fields = {
    for (final resource in MarketResource.values)
      resource: TextEditingController(
        text: '${widget.current?[resource] ?? 0}',
      ),
  };
  String? _error;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final amounts = <MarketResource, int>{};
    for (final entry in _fields.entries) {
      final value = _number(entry.value.text, 0, 1000000000);
      if (value == null) {
        setState(() => _error = 'تحقق من القيم الثلاث.');
        return;
      }
      amounts[entry.key] = value;
    }
    Navigator.pop(context, amounts);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.current != null)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('السعر للقطعة بالكونز. اكتب صفرًا لإيقاف بيع المورد.'),
          ),
        for (final entry in _fields.entries)
          _numericField(entry.value, entry.key.label),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(onPressed: _submit, child: Text(widget.action)),
    ],
  );
}

class TribeMarketScreen extends StatefulWidget {
  const TribeMarketScreen({
    super.key,
    required this.castle,
    required this.buyerTribe,
    this.canRent = false,
  });

  final WorldCastle castle;
  final String buyerTribe;
  final bool canRent;

  @override
  State<TribeMarketScreen> createState() => _TribeMarketScreenState();
}

class _TribeMarketScreenState extends State<TribeMarketScreen> {
  late final _market = _service.market(widget.castle.id);
  final _terms = _service.terms();
  bool _busy = false;

  Future<void> _run(Future<void> Function() work, String message) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
      if (mounted) _message(context, message);
    } catch (error) {
      if (mounted)
        _message(
          context,
          error is StateError ? error.message : 'تعذّر إتمام العملية.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rent(TribeMarketTerms terms) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد إيجار السوق'),
        content: Text(
          'الإيجار لمدة ${terms.days} يوم مقابل ${terms.price} كونز. يضيف مالك التطبيق المخزون بعد تفعيل العقد.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد الإيجار'),
          ),
        ],
      ),
    );
    if (mounted && accepted == true) {
      await _run(
        () => _service.rent(widget.castle.id, terms),
        'تم تأجير السوق.',
      );
    }
  }

  Future<void> _changePrices(TribeMarket market) async {
    final amounts = await _amountsDialog(
      context,
      'أسعار الموارد',
      'حفظ الأسعار',
      current: market.prices,
    );
    if (mounted && amounts != null) {
      await _run(() => _service.prices(market, amounts), 'تم حفظ الأسعار.');
    }
  }

  Future<void> _buy(TribeMarket market, MarketResource resource) async {
    final quantity = await showDialog<int>(
      context: context,
      builder: (context) => _MarketPurchaseDialog(
        resource: resource,
        stock: market.stock[resource]!,
        price: market.prices[resource]!,
      ),
    );
    if (mounted && quantity != null) {
      await _run(
        () => _service.buy(market, resource, quantity),
        'وصلت الموارد إلى مخزون قلعتك.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: Text('سوق ${widget.castle.name}')),
      body: StreamBuilder<TribeMarket?>(
        stream: _market,
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Center(child: Text('تعذّر تحميل السوق.'));
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final market = snapshot.data;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    colors: [_marketRed, _marketBlue],
                  ),
                ),
                child: Image.asset(TribeMarketService.artwork, height: 168),
              ),
              const SizedBox(height: 16),
              if (market != null && market.activeAt(DateTime.now()))
                ..._activeMarket(market)
              else if (widget.canRent)
                StreamBuilder<TribeMarketTerms>(
                  stream: _terms,
                  builder: (context, snapshot) {
                    final terms = snapshot.data;
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (terms == null || !terms.enabled) {
                      return const Text('التأجير غير متاح حاليًا.');
                    }
                    return FilledButton.icon(
                      onPressed: _busy ? null : () => _rent(terms),
                      icon: const Icon(Icons.storefront),
                      label: Text(
                        'استأجر السوق · ${terms.days} يوم · ${terms.price} كونز',
                      ),
                    );
                  },
                )
              else
                const Text('هذا السوق مغلق حاليًا.'),
            ],
          );
        },
      ),
    ),
  );

  List<Widget> _activeMarket(TribeMarket market) {
    final seller = market.sellerUid == FirebaseAuth.instance.currentUser?.uid;
    final sameTribe = widget.buyerTribe == market.id;
    final end = MaterialLocalizations.of(context)
        .formatMediumDate(market.endsAt.toLocal());
    return [
      ListTile(
        title: Text('الإيجار ساري حتى $end'),
        trailing: seller
            ? TextButton(
                onPressed: _busy ? null : () => _changePrices(market),
                child: const Text('تحديد الأسعار'),
              )
            : null,
      ),
      if (seller && market.stock.values.every((amount) => amount == 0))
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('يضيف مالك التطبيق موارد عقد الإيجار من لوحة المالك.'),
        ),
      for (final resource in MarketResource.values)
        Card(
          child: ListTile(
            title: Text(resource.label),
            subtitle: Text(
              'المتاح ${market.stock[resource]} · ${market.prices[resource] == 0 ? 'غير معروض' : '${market.prices[resource]} كونز للواحدة'}',
            ),
            trailing: seller || sameTribe
                ? null
                : FilledButton(
                    onPressed:
                        _busy ||
                            market.stock[resource] == 0 ||
                            market.prices[resource] == 0
                        ? null
                        : () => _buy(market, resource),
                    child: const Text('شراء'),
                  ),
          ),
        ),
    ];
  }
}

class _MarketPurchaseDialog extends StatefulWidget {
  const _MarketPurchaseDialog({
    required this.resource,
    required this.stock,
    required this.price,
  });
  final MarketResource resource;
  final int stock;
  final int price;

  @override
  State<_MarketPurchaseDialog> createState() => _MarketPurchaseDialogState();
}

class _MarketPurchaseDialogState extends State<_MarketPurchaseDialog> {
  final _quantity = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _quantity.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = _number(_quantity.text, 1, widget.stock);
    final cost = count == null ? null : count * widget.price;
    return AlertDialog(
      title: Text('شراء ${widget.resource.label}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _numericField(_quantity, 'الكمية (حتى ${widget.stock})'),
          if (cost != null) Text('الإجمالي $cost كونز'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: cost == null || cost > 1000000000
              ? null
              : () => Navigator.pop(context, count),
          child: const Text('تأكيد الشراء'),
        ),
      ],
    );
  }
}

class TribeMarketAdminScreen extends StatefulWidget {
  const TribeMarketAdminScreen({super.key});

  @override
  State<TribeMarketAdminScreen> createState() => _TribeMarketAdminScreenState();
}

class _TribeMarketAdminScreenState extends State<TribeMarketAdminScreen> {
  final _terms = _service.terms();
  final _markets = _service.markets();
  final _castles = const TribeWorldService().castles();
  bool _busy = false;

  Future<void> _perform(Future<void> Function() work, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
      if (mounted) _message(context, success);
    } catch (error) {
      if (mounted) {
        _message(
          context,
          error is StateError ? error.message : 'تعذّر حفظ التعديل.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _grant(TribeMarket market, String name) async {
    final amounts = await _amountsDialog(
      context,
      'منح موارد لسوق $name',
      'منح الموارد',
    );
    if (mounted && amounts != null) {
      await _perform(
        () => _service.grant(market, amounts),
        'تمت إضافة الموارد لمخزون السوق.',
      );
    }
  }

  Future<void> _configure(TribeMarketTerms terms) async {
    final updated = await showDialog<(bool, int, int, int)>(
      context: context,
      builder: (_) => _MarketTermsDialog(terms: terms),
    );
    if (mounted && updated != null) {
      await _perform(
        () =>
            _service.configure(updated.$1, updated.$2, updated.$3, updated.$4),
        'تم حفظ إعدادات التأجير.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('إدارة أسواق القلاع')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<TribeMarketTerms>(
            stream: _terms,
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return const Text('تعذّر تحميل إعدادات الإيجار.');
              final terms = snapshot.data;
              if (terms == null) return const LinearProgressIndicator();
              return ListTile(
                title: const Text('عقود الإيجار الجديدة'),
                subtitle: Text(
                  terms.enabled
                      ? '${terms.price} كونز · ${terms.days} يوم · الحد ${terms.maxMarkets} أسواق'
                      : 'التأجير موقوف',
                ),
                trailing: OutlinedButton(
                  onPressed: _busy ? null : () => _configure(terms),
                  child: const Text('الإعدادات'),
                ),
              );
            },
          ),
          const Divider(),
          Text(
            'الأسواق المستأجرة',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          StreamBuilder<List<WorldCastle>>(
            stream: _castles,
            builder: (context, castles) => StreamBuilder<List<TribeMarket>>(
              stream: _markets,
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return const Text('تعذّر تحميل عقود الإيجار.');
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final now = DateTime.now();
                final active = snapshot.data!
                    .where((market) => market.activeAt(now))
                    .toList();
                if (active.isEmpty)
                  return const Text('ما فيه أسواق مستأجرة حاليًا.');
                final names = {
                  for (final castle in castles.data ?? const <WorldCastle>[])
                    castle.id: castle.name,
                };
                return Column(
                  children: [
                    for (final market in active)
                      ListTile(
                        title: Text(names[market.id] ?? market.id),
                        subtitle: Text(
                          MarketResource.values
                              .map(
                                (item) => '${item.label} ${market.stock[item]}',
                              )
                              .join(' · '),
                        ),
                        trailing: OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _grant(
                                  market,
                                  names[market.id] ?? market.id,
                                ),
                          child: const Text('منح موارد'),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _MarketTermsDialog extends StatefulWidget {
  const _MarketTermsDialog({required this.terms});
  final TribeMarketTerms terms;

  @override
  State<_MarketTermsDialog> createState() => _MarketTermsDialogState();
}

class _MarketTermsDialogState extends State<_MarketTermsDialog> {
  late final _price = TextEditingController(text: '${widget.terms.price}');
  late final _days = TextEditingController(text: '${widget.terms.days}');
  late final _maxMarkets = TextEditingController(
    text: '${widget.terms.maxMarkets}',
  );
  late bool _enabled = widget.terms.enabled;
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    _days.dispose();
    _maxMarkets.dispose();
    super.dispose();
  }

  void _save() {
    final price = _number(_price.text, 0, 1000000000);
    final days = _number(_days.text, 1, 365);
    final maxMarkets = _number(_maxMarkets.text, 1, 2147483647);
    if (price == null || days == null) {
      setState(() => _error = 'أدخل سعرًا صحيحًا ومدة من ١ إلى ٣٦٥ يومًا.');
      return;
    }
    if (maxMarkets == null) {
      setState(() => _error = 'أدخل عددًا صالحًا للأسواق المتاحة للإيجار.');
      return;
    }
    Navigator.pop(context, (_enabled, price, days, maxMarkets));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('شروط إيجار السوق'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('فتح التأجير'),
          value: _enabled,
          onChanged: (value) => setState(() => _enabled = value),
        ),
        _numericField(_price, 'الإيجار بالكونز (صفر للمجاني)'),
        _numericField(_days, 'مدة الإيجار بالأيام'),
        _numericField(_maxMarkets, 'الحد الأقصى للأسواق المستأجرة'),
        if (_error case final error?) Text(error),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(onPressed: _save, child: const Text('حفظ')),
    ],
  );
}
