// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/coin_store_service.dart';
import '../services/coin_top_up_service.dart';
import '../services/wheel_wallet_service.dart';
import '../widgets/burgundy_theme.dart';
import 'coin_top_up_screen.dart';

const _gold = Color(0xFFFFDEA0);
const _wine = Color(0xFF390812);
const _ivory = Color(0xFFFFF6E8);
const _ink = Color(0xFF301C13);
const _copper = Color(0xFF984610);
const _artwork = 'assets/profile/ivory-wallet.webp';
const _service = CoinStoreService();
const _topUp = CoinTopUpService();
const _purchaseSettings = CoinPurchaseSettings();

String _riyalAmount(int halalas) {
  final riyals = halalas ~/ 100;
  final fraction = halalas % 100;
  return fraction == 0
      ? '$riyals'
      : '$riyals.${fraction.toString().padLeft(2, '0')}';
}

String _coins(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);

class CoinStoreScreen extends StatefulWidget {
  const CoinStoreScreen({super.key, this.walletUid});

  final String? walletUid;

  @override
  State<CoinStoreScreen> createState() => _CoinStoreScreenState();
}

class _CoinStoreScreenState extends State<CoinStoreScreen> {
  late Stream<CoinStoreConfig> _catalog = _service.watch();
  Timer? _offerTimer;
  DateTime? _nextBoundary;

  late final _instructions = _topUp.watchInstructions();
  late final _purchaseMode = _purchaseSettings.watch();
  bool _ordering = false;

  @override
  void initState() {
    super.initState();
    if (widget.walletUid != null) {
      unawaited(const WheelWalletService().state().then<void>((_) {}, onError: (Object _) {}));
    }
  }

  void _openHistory() {
    final uid = widget.walletUid;
    if (uid == null || FirebaseAuth.instance.currentUser?.uid != uid) return;
    Navigator.of(context).push<void>(
      ThemedPageRoute(page: 'CoinTopUpScreen',builder: (_) => CoinTopUpScreen(uid: uid)),
    );
  }

  Future<void> _claim(int index, CoinPackage pack) async {
    final user = FirebaseAuth.instance.currentUser;
    if (_ordering || user == null) return;
    setState(() => _ordering = true);
    try {
      await _topUp.claimFree(uid: user.uid, index: index, coins: pack.coins);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم الشحن المجاني. تقدر تشوفه في محفظتي.')),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر الشحن المجاني. تحقّق من وضع المتجر وحاول مرة أخرى.')),
      );
    } finally {
      if (mounted) setState(() => _ordering = false);
    }
  }

  Future<void> _request(int index, CoinPackage pack, int price) async {
    final user = FirebaseAuth.instance.currentUser;
    if (_ordering || user == null) return;
    setState(() => _ordering = true);
    try {
      var reference = '';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('طلب شحن يدوي'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${_coins(pack.coins)} كونز · ${_riyalAmount(price)} ر.س'),
              const Text('يراجع المالك الطلب ويعتمده بعد التحقق من الدفع.'),
              TextField(
                maxLength: 80,
                onChanged: (value) => reference = value,
                decoration: const InputDecoration(labelText: 'مرجع التحويل إن توفر'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('إرسال الطلب')),
          ],
        ),
      );
      if (!mounted || confirmed != true || FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      await _topUp.request(uid: user.uid, index: index, coins: pack.coins,
          priceHalalas: price, reference: reference);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال الطلب. تابع حالته في محفظتي.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر إرسال الطلب. حدّث المتجر وتحقق من سعر الباقة.')),
        );
      }
    } finally {
      if (mounted) setState(() => _ordering = false);
    }
  }

  void _updateOfferSchedule(CoinOffer offer, DateTime now) {
    final starts = offer.startsAt;
    final ends = offer.endsAt;
    final next = !offer.enabled || starts == null || ends == null
        ? null
        : now.isBefore(starts)
        ? starts
        : now.isBefore(ends)
        ? ends
        : null;
    if (next == _nextBoundary) return;
    _offerTimer?.cancel();
    _nextBoundary = next;
    if (next != null) {
      // Cap the timer to keep long schedules safe on the web.
      final until = next.difference(now);
      const maximum = Duration(hours: 12);
      _offerTimer = Timer(until < maximum ? until : maximum, () {
        if (mounted) setState(() => _nextBoundary = null);
      });
    }
  }

  @override
  void dispose() {
    _offerTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.walletUid;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Theme(
        data: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: _copper,
            primary: _copper,
            surface: _ivory,
            onSurface: _ink,
          ),
          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
          scaffoldBackgroundColor: _ivory,
        ),
        child: Scaffold(
          appBar: AppBar(
            title: Text(uid == null ? 'متجر الكونزات' : 'محفظتي'),
            centerTitle: true,
            backgroundColor: _ivory,
            foregroundColor: _ink,
            actions: [
              if (uid != null)
                IconButton(
                  tooltip: 'سجل الشحن والهدايا',
                  onPressed: _openHistory,
                  icon: const Icon(Icons.receipt_long_outlined),
                ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: StreamBuilder<CoinPurchaseMode>(
                  stream: _purchaseMode,
                  builder: (context, snapshot) => ListView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                    children: [
                      if (uid != null) ...[
                        _WalletHistoryButton(onPressed: _openHistory),
                        const SizedBox(height: 12),
                        _WalletBalance(key: ValueKey(uid), uid: uid),
                        const SizedBox(height: 20),
                      ],
                      const Text(
                        'باقات الكونز',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 12),
                      if (snapshot.hasError)
                        const Text('تعذّر تحميل وضع المتجر.')
                      else if (snapshot.data case final mode?)
                        _packages(free: mode == CoinPurchaseMode.free)
                      else
                        const Center(child: CircularProgressIndicator()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _packages({required bool free}) => StreamBuilder<CoinStoreConfig>(
      stream: _catalog,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _LoadError(
            retry: () => setState(() => _catalog = _service.watch()),
          );
        }
        final config = snapshot.data;
        if (config == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final now = DateTime.now();
        final offer = config.offer;
        _updateOfferSchedule(offer, now);
        final showOffer = !free && offer.activeAt(now) && config.hasDiscountedPackage(offer);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showOffer)
              _IvoryCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.local_offer_outlined, color: _copper),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        offer.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _copper,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (free)
              const ListTile(
                title: Text('الشحن المجاني مفعّل'),
                subtitle: Text('الكونزات المجانية تظهر في محفظتي. ترقية VIP متوقفة حالياً.'),
              )
            else StreamBuilder<String>(
              stream: _instructions,
              builder: (context, snapshot) {
                final instructions = snapshot.data ?? '';
                return ListTile(
                  title: const Text('الشحن بطلب يدوي'),
                  subtitle: Text(instructions.isEmpty
                      ? 'أرسل طلب الباقة وتابع حالته من محفظتي.'
                      : instructions),
                );
              },
            ),
            LayoutBuilder(
              builder: (context, bounds) {
                const gap = 10.0;
                final textScale = MediaQuery.textScalerOf(context).scale(16);
                final columns = bounds.maxWidth >= 300 && textScale < 22
                    ? 3 : bounds.maxWidth >= 215 && textScale < 27 ? 2 : 1;
                final width = (bounds.maxWidth - (columns - 1) * gap) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final (index, pack) in config.packages.indexed)
                      SizedBox(
                        width: width,
                        child: _PackageCard(
                          index: index,
                          pack: pack,
                          free: free,
                          offer: showOffer && offer.appliesTo(index) ? offer : null,
                          onRequest: _ordering || (!free && pack.priceHalalas == 0)
                              ? null
                              : (price) => free ? _claim(index, pack) : _request(index, pack, price),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
  );
}

class _WalletHistoryButton extends StatelessWidget {
  const _WalletHistoryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: _copper,
      foregroundColor: _ivory,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      minimumSize: const Size(0, 56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    onPressed: onPressed,
    child: const Row(
      children: [
        Icon(Icons.card_giftcard_outlined),
        SizedBox(width: 10),
        Expanded(child: Text('سجل الشحن والهدايا')),
        Icon(Icons.chevron_left),
      ],
    ),
  );
}

class _WalletBalance extends StatefulWidget {
  const _WalletBalance({super.key, required this.uid});

  final String uid;

  @override
  State<_WalletBalance> createState() => _WalletBalanceState();
}

class _WalletBalanceState extends State<_WalletBalance> {
  late final _orders = _topUp.watchOwnOrders(widget.uid);
  late final _wallet = FirebaseFirestore.instance.doc('wallets/${widget.uid}').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<CoinTopUpOrder>>(
    stream: _orders,
    builder: (context, orders) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _wallet,
      builder: (context, wallet) {
        final ordersTotal = orders.data?.fold<int>(0, (sum, order) =>
          sum + (order.status == 'approved' ? order.coins : 0));
        final delta = wallet.data?.data()?['spaceCoinDelta'] as int? ?? 0;
        final balance = ordersTotal == null || !wallet.hasData ? null : ordersTotal + delta;
        return _IvoryCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('رصيد الكونز', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    if (orders.hasError || wallet.hasError)
                      const Text('تعذّر تحميل الرصيد')
                    else
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          balance == null ? '…' : _coins(balance),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: SizedBox(
                  height: 94,
                  child: _WalletArt(Rect.fromLTWH(68, 354, 310, 243)),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _WalletArt extends StatelessWidget {
  const _WalletArt(this.region);

  final Rect region;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: region.width,
        height: region.height,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: -region.left,
              top: -region.top,
              width: 1024,
              height: 1536,
              child: Image.asset(_artwork, fit: BoxFit.fill),
            ),
          ],
        ),
      ),
    ),
  );
}

class _IvoryCard extends StatelessWidget {
  const _IvoryCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFEDD5), Color(0xFFFFFAF2)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFEDC998)),
      boxShadow: const [BoxShadow(
        color: Color(0x16BA702D), blurRadius: 8, offset: Offset(0, 3),
      )],
    ),
    child: child,
  );
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.index, required this.pack, required this.free,
    required this.offer, this.onRequest,
  });

  static const _art = [
    Rect.fromLTWH(758, 777, 150, 133),
    Rect.fromLTWH(410, 770, 210, 143),
    Rect.fromLTWH(87, 765, 200, 149),
    Rect.fromLTWH(723, 1106, 241, 154),
    Rect.fromLTWH(395, 1099, 253, 160),
    Rect.fromLTWH(65, 1097, 220, 168),
  ];

  final int index;
  final CoinPackage pack;
  final bool free;
  final CoinOffer? offer;
  final ValueChanged<int>? onRequest;

  @override
  Widget build(BuildContext context) {
    final price = pack.priceHalalas;
    final promotion = offer;
    final discounted = price > 0 && promotion != null
        ? promotion.discountedPrice(price)
        : price;
    return _IvoryCard(
      child: Column(
        children: [
          SizedBox(
            height: 64,
            child: _WalletArt(_art[index.clamp(0, _art.length - 1).toInt()]),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _coins(pack.coins),
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
          ),
          if (discounted < price) ...[
            Text(
              '${_riyalAmount(price)} ر.س',
              textAlign: TextAlign.center,
              style: const TextStyle(decoration: TextDecoration.lineThrough),
            ),
            Text(
              'خصم ${promotion!.discount}٪',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _copper, fontWeight: FontWeight.bold),
            ),
          ],
          Text(
            free ? 'مجاني' : price == 0 ? 'السعر قريبًا' : '${_riyalAmount(discounted)} ر.س',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, color: _copper),
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _copper,
                foregroundColor: _ivory,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: onRequest == null ? null : () => onRequest!(discounted),
              child: Text(free ? 'شحن مجاني' : 'طلب شحن', textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}

class CoinStoreAdminScreen extends StatefulWidget {
  const CoinStoreAdminScreen({super.key});

  @override
  State<CoinStoreAdminScreen> createState() => _CoinStoreAdminScreenState();
}

class _CoinStoreAdminScreenState extends State<CoinStoreAdminScreen> {
  late Stream<CoinStoreConfig> _catalog = _service.watch();

  @override
  Widget build(BuildContext context) => _StorePage(
    title: 'إدارة متجر الكونزات',
    child: StreamBuilder<CoinStoreConfig>(
      stream: _catalog,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _LoadError(
            retry: () => setState(() => _catalog = _service.watch()),
          );
        }
        final config = snapshot.data;
        return config == null
            ? const Center(child: CircularProgressIndicator())
            : _CatalogEditor(
                key: ValueKey(config.revision),
                config: config,
              );
      },
    ),
  );
}

class _StoreModeControl extends StatefulWidget {
  const _StoreModeControl();

  @override
  State<_StoreModeControl> createState() => _StoreModeControlState();
}

class _StoreModeControlState extends State<_StoreModeControl> {
  late final _mode = _purchaseSettings.watch();
  bool _saving = false;

  Future<void> _save(bool paid) async {
    setState(() => _saving = true);
    try {
      await _purchaseSettings.save(paid ? CoinPurchaseMode.paid : CoinPurchaseMode.free);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حفظ وضع المتجر.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<CoinPurchaseMode>(
    stream: _mode,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const ListTile(title: Text('تعذّر تحميل وضع المتجر.'));
      final mode = snapshot.data;
      final paid = mode == CoinPurchaseMode.paid;
      return SwitchListTile(
        title: const Text('الشحن بفلوس حقيقية'),
        subtitle: Text(mode == null ? 'جارٍ تحميل الوضع…' : paid
            ? 'مدفوع · يعتمد الشحن بعد التحقق من الدفع، ويحسب تقدّم VIP.'
            : 'مجاني · الشحن فوري وتقدّم VIP متوقف.'),
        value: paid,
        onChanged: mode == null || _saving ? null : _save,
      );
    },
  );
}

class _CatalogEditor extends StatefulWidget {
  const _CatalogEditor({super.key, required this.config});

  final CoinStoreConfig config;

  @override
  State<_CatalogEditor> createState() => _CatalogEditorState();
}

class _CatalogEditorState extends State<_CatalogEditor> {
  static const _titles = ['خصومات', 'عروض', 'عروض الجمعة'];
  static const _saudiOffset = Duration(hours: 3);
  final _form = GlobalKey<FormState>();
  late final _quantities = [
    for (final pack in widget.config.packages)
      TextEditingController(text: pack.coins.toString()),
  ];
  late final _prices = [
    for (final pack in widget.config.packages)
      TextEditingController(text: pack.priceHalalas == 0
          ? '' : _riyalAmount(pack.priceHalalas)),
  ];
  late final _title = TextEditingController(text: widget.config.offer.title);
  late final _discount = TextEditingController(
    text: widget.config.offer.discount.toString(),
  );
  late var _enabled = widget.config.offer.enabled;
  late var _packageIndex = widget.config.offer.packageIndex;
  late var _startsAt = widget.config.offer.startsAt;
  late var _endsAt = widget.config.offer.endsAt;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [..._quantities, ..._prices, _title, _discount]) {
      controller.dispose();
    }
    super.dispose();
  }

  String _numeric(String text) => text.trim().replaceAllMapped(
    RegExp('[٠-٩۰-۹]'),
    (match) {
      final code = match[0]!.codeUnitAt(0);
      return (code >= 0x06F0 ? code - 0x06F0 : code - 0x0660).toString();
    },
  ).replaceAll('٫', '.');

  int? _whole(String text) {
    final input = _numeric(text);
    return RegExp(r'^\d+$').hasMatch(input) ? int.tryParse(input) : null;
  }

  int? _halalas(String text) {
    final input = _numeric(text);
    if (input.isEmpty) return 0;
    if (!RegExp(r'^\d{1,5}(\.\d{1,2})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final whole = int.parse(parts.first);
    final fraction = parts.length == 2
        ? int.parse(parts.last.padRight(2, '0'))
        : 0;
    return whole * 100 + fraction;
  }

  void _message(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  void _loadDefaultPackages() {
    for (final (index, pack) in CoinStoreConfig.initial.packages.indexed) {
      _quantities[index].text = pack.coins.toString();
      _prices[index].text = _riyalAmount(pack.priceHalalas);
    }
    _message('تم تعبئة الباقات السبع. عدّل الأسعار ثم اضغط حفظ.');
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final coins = _quantities.map((field) => _whole(field.text)).toList();
    final prices = _prices.map((field) => _halalas(field.text)).toList();
    if (coins.any((value) => value == null || value < 1 || value > 1000000000) ||
        prices.contains(null)) {
      _message('راجع أعداد الكونزات وأسعار الباقات السبع.');
      return;
    }
    if (_enabled && (_startsAt == null || _endsAt == null ||
        !_endsAt!.isAfter(_startsAt!))) {
      _message('حدد بداية العرض ونهاية بعدها.');
      return;
    }
    final offer = CoinOffer(
      enabled: _enabled,
      title: _title.text.trim(),
      packageIndex: _packageIndex,
      discount: _whole(_discount.text)!,
      startsAt: _startsAt,
      endsAt: _endsAt,
    );
    final config = CoinStoreConfig(
      packages: [
        for (final (index, quantity) in coins.indexed)
          CoinPackage(quantity!, prices[index]!),
      ],
      offer: offer,
      revision: widget.config.revision,
    );
    if (offer.enabled && !config.hasDiscountedPackage(offer)) {
      _message('حدد سعرًا للباقة قبل تفعيل الخصم عليها.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await _service.save(config);
      if (messenger.mounted) {
        messenger.showSnackBar(const SnackBar(
          content: Text('تم حفظ باقات الكونزات والعرض.'),
        ));
      }
    } on CoinStoreConflict {
      if (mounted) _message('تغيّرت إعدادات المتجر. افتحها مجددًا قبل الحفظ.');
    } catch (_) {
      if (mounted) _message('تعذّر حفظ إعدادات المتجر.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate({required bool start}) async {
    final selected = start ? _startsAt : _endsAt;
    final saudiTime = (selected ?? DateTime.now()).toUtc().add(_saudiOffset);
    final initial = DateTime(saudiTime.year, saudiTime.month, saudiTime.day);
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: start ? 'تاريخ بداية العرض' : 'تاريخ نهاية العرض',
      confirmText: 'اختيار',
      cancelText: 'إلغاء',
      textDirection: TextDirection.rtl,
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: saudiTime.hour, minute: saudiTime.minute),
      helpText: 'الوقت بتوقيت السعودية',
      confirmText: 'اختيار',
      cancelText: 'إلغاء',
    );
    if (!mounted || time == null) return;
    final utc = DateTime.utc(
      date.year, date.month, date.day, time.hour, time.minute,
    ).subtract(_saudiOffset);
    setState(() {
      if (start) {
        _startsAt = utc;
      } else {
        _endsAt = utc;
      }
    });
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return 'اختيار التاريخ والوقت';
    final time = date.toUtc().add(_saudiOffset);
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '${time.day}/${time.month}/${time.year} · $hour:$minute';
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    String? Function(String) validate, {
    bool decimal = false,
  }) => TextFormField(
    controller: controller,
    enabled: !_saving,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    textDirection: TextDirection.ltr,
    decoration: InputDecoration(labelText: label, errorMaxLines: 2),
    validator: (value) => validate(value ?? ''),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
      children: [
        const _StoreModeControl(),
        _GoldPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('عروض متجر الكونزات',
                  style: TextStyle(color: _gold, fontSize: 20,
                    fontWeight: FontWeight.bold)),
              SwitchListTile(
                title: const Text('تفعيل العرض'),
                contentPadding: EdgeInsets.zero,
                value: _enabled,
                onChanged: _saving ? null : (value) => setState(() => _enabled = value),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final preset in _titles)
                    ActionChip(
                      label: Text(preset),
                      onPressed: _saving ? null : () => _title.text = preset,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _title,
                enabled: !_saving,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'عنوان العرض'),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'اكتب عنوان العرض.'
                    : null,
              ),
              DropdownButtonFormField<int>(
                initialValue: _packageIndex,
                decoration: const InputDecoration(labelText: 'الباقة المخفّضة'),
                items: [
                  const DropdownMenuItem(value: -1, child: Text('كل الباقات')),
                  for (var index = 0; index < _quantities.length; index++)
                    DropdownMenuItem(value: index, child: Text('الباقة ${index + 1}')),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _packageIndex = value!),
              ),
              const SizedBox(height: 10),
              _numberField(_discount, 'نسبة الخصم ٪', (value) {
                final number = _whole(value);
                return number == null || number < 1 || number > 99
                    ? 'أدخل نسبة من ١ إلى ٩٩.'
                    : null;
              }),
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('بداية العرض'),
                subtitle: Text(_dateLabel(_startsAt)),
                onTap: _saving ? null : () => _pickDate(start: true),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: const Text('نهاية العرض'),
                subtitle: Text(_dateLabel(_endsAt)),
                onTap: _saving ? null : () => _pickDate(start: false),
              ),
              const Text('الأوقات بتوقيت السعودية',
                  style: TextStyle(color: BurgundyTheme.muted)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text('باقات الكونزات',
            style: TextStyle(color: _gold, fontSize: 20,
              fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _saving ? null : _loadDefaultPackages,
          icon: const Icon(Icons.playlist_add),
          label: const Text('تعبئة الباقات السبع المقترحة'),
        ),
        const SizedBox(height: 8),
        for (final (index, quantity) in _quantities.indexed) ...[
          _GoldPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('الباقة ${index + 1}'),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: _numberField(quantity, 'عدد الكونزات', (value) {
                    final coins = _whole(value);
                    return coins == null || coins < 1 || coins > 1000000000
                        ? 'أدخل عددًا صحيحًا.'
                        : null;
                  })),
                  const SizedBox(width: 8),
                  Expanded(child: _numberField(
                    _prices[index],
                    'السعر بالريال',
                    (value) => _halalas(value) == null ? 'أدخل سعرًا صحيحًا.' : null,
                    decimal: true,
                  )),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ الباقات والعرض'),
        ),
      ],
    ),
  );
}

class _StorePage extends StatelessWidget {
  const _StorePage({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = BurgundyTheme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(primary: _gold, onPrimary: _wine),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _gold,
            foregroundColor: _wine,
            disabledBackgroundColor: const Color(0xFF705438),
            disabledForegroundColor: const Color(0xFFFDE9CF),
          ),
        ),
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: Text(title), centerTitle: true),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              color: _wine,
              image: DecorationImage(
                image: AssetImage('assets/profile/burgundy-satin.webp'),
                fit: BoxFit.cover,
                opacity: .32,
              ),
            ),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoldPanel extends StatelessWidget {
  const _GoldPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF65142C), Color(0xFF390812)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: _gold.withValues(alpha: .62)),
    ),
    child: child,
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.retry});

  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('تعذّر تحميل إعدادات متجر الكونزات.'),
        TextButton(onPressed: retry, child: const Text('أعد المحاولة')),
      ],
    ),
  );
}
