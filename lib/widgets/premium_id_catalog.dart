// ignore_for_file: deprecated_member_use
import 'dart:ui' show ImageFilter;
import 'dart:convert';
import '../services/room_photo.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/premium_id_store.dart';
import 'premium_id_color.dart';

class PremiumIdCatalog extends StatefulWidget {
  const PremiumIdCatalog({
    super.key,
    this.owner = false,
    this.hasAlias = false,
    this.allowOwnerPurchase = false,
  });

  final bool owner;
  final bool hasAlias;
  final bool allowOwnerPurchase;

  @override
  State<PremiumIdCatalog> createState() => _PremiumIdCatalogState();
}

enum _IdCategory {
  all('الكل'),
  repeated('متكررة'),
  paired('ثنائية'),
  consecutive('متتابعة');

  const _IdCategory(this.label);
  final String label;

  bool matches(String value) {
    if (this == all) return true;
    if (!RegExp(r'^[0-9]+$').hasMatch(value)) return false;
    final digits = value.codeUnits;
    switch (this) {
      case all:
        return true;
      case repeated:
        return digits.length > 1 && digits.toSet().length < digits.length;
      case paired:
        return digits.toSet().length == 2;
      case consecutive:
        if (digits.length < 2) return false;
        final step = digits[1] - digits[0];
        return step.abs() == 1 &&
            List.generate(
              digits.length - 1,
              (i) => digits[i + 1] - digits[i],
            ).every((difference) => difference == step);
    }
  }
}

class _PremiumIdCatalogState extends State<PremiumIdCatalog> {
  final _service = const PremiumIdStore();
  late final _listings = _service.watchListings();
  bool _busy = false;
  String _query = '';
  _IdCategory _category = _IdCategory.all;

  String _normalize(String value) =>
      value.trim().toLowerCase().replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (match) {
        final code = match[0]!.codeUnitAt(0);
        return (code - (code >= 0x6f0 ? 0x6f0 : 0x660)).toString();
      });

  Future<void> _apply(Future<void> Function() action, String message) async {
    if (!mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await action();
      _feedback(message);
    } catch (error) {
      _feedback(
        error is StateError
            ? error.message
            : 'تعذّر إكمال العملية. حاول مرة أخرى.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _feedback(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _edit([
    PremiumIdListing? current,
    bool priceOnly = false,
  ]) async {
    if (_busy || !widget.owner) return;
    final listing = await showDialog<PremiumIdListing>(
      context: context,
      builder: (_) => _ListingEditor(current: current, priceOnly: priceOnly),
    );
    if (!mounted || !widget.owner || listing == null) return;
    await _apply(() => _service.list(listing), 'تم حفظ عرض الآيدي في المتجر.');
  }

  Future<void> _purchase(PremiumIdListing listing) async {
    if (listing.priceSar > 0 && listing.price == 0) {
      _feedback('الدفع بالريال غير متاح حاليًا.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('شراء آيدي مميز'),
        content: Text(
          listing.price == 0
              ? 'هل تريد تفعيل الآيدي ${listing.displayId} مجانًا؟'
              : 'سيُخصم ${listing.price} كونز من رصيدك لتفعيل الآيدي ${listing.displayId}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(listing.price == 0 ? 'تفعيل' : 'تأكيد الشراء'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _apply(() => _service.purchase(listing), 'تم تفعيل الآيدي المميز.');
    }
  }

  Widget _ownerMenu(PremiumIdListing listing) => PopupMenuButton<String>(
        enabled: !_busy,
        tooltip: 'إدارة عرض الآيدي',
        color: const Color(0xFF2A2227),
        iconColor: const Color(0xFFF9E3B1),
        onSelected: (action) {
          if (!widget.owner) return;
          switch (action) {
            case 'price':
              _edit(listing, true);
            case 'edit':
              _edit(listing);
            case 'unlist':
              _apply(
                () => _service.unlist(listing.displayId),
                'تمت إزالة الآيدي من المتجر.',
              );
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'price', child: Text('تحديد السعر')),
          PopupMenuItem(value: 'edit', child: Text('تعديل السعر واللون')),
          PopupMenuItem(value: 'unlist', child: Text('إزالة من المتجر')),
        ],
      );

  @override
  Widget build(BuildContext context) => StreamBuilder<List<PremiumIdListing>>(
        stream: _listings,
        builder: (context, snapshot) {
          final listings = snapshot.data ?? const <PremiumIdListing>[];
          final filtered = listings.where((listing) {
            final id = _normalize(listing.displayId);
            return id.contains(_query) && _category.matches(id);
          }).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.owner)
                FilledButton.icon(
                  onPressed: _busy ? null : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('عرض آيدي في المتجر'),
                )
              else if (widget.hasAlias)
                const ListTile(title: Text('حسابك لديه آيدي مميز بالفعل.')),
              if (_busy) const LinearProgressIndicator(),
              const SizedBox(height: 8),
              TextField(
                textInputAction: TextInputAction.search,
                onChanged: (value) =>
                    setState(() => _query = _normalize(value)),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'ابحث عن آيدي مميز',
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final category in _IdCategory.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(category.label),
                          selected: _category == category,
                          onSelected: (_) =>
                              setState(() => _category = category),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (snapshot.hasError)
                const ListTile(title: Text('تعذّر تحميل عروض الآيديات.'))
              else if (!snapshot.hasData)
                const LinearProgressIndicator()
              else if (listings.isEmpty)
                const ListTile(
                    title: Text('لا توجد آيديات مميزة معروضة حاليًا.'))
              else if (filtered.isEmpty)
                const ListTile(title: Text('لا توجد آيديات مطابقة للبحث.'))
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 10.0;
                    final width = constraints.maxWidth >= 290
                        ? (constraints.maxWidth - gap) / 2
                        : constraints.maxWidth;
                    final canPurchase = !_busy &&
                        !widget.hasAlias &&
                        (!widget.owner || widget.allowOwnerPurchase);
                    return BackdropGroup(
                      child: Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final listing in filtered)
                            SizedBox(
                              key: ValueKey(listing.displayId),
                              width: width,
                              child: _GlassIdCard(
                                listing: listing,
                                menu: widget.owner ? _ownerMenu(listing) : null,
                                onEditPrice: widget.owner && !_busy
                                    ? () => _edit(listing, true)
                                    : null,
                                onPurchase: canPurchase
                                    ? () => _purchase(listing)
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          );
        },
      );
}

class _GlassIdCard extends StatelessWidget {
  const _GlassIdCard({
    required this.listing,
    this.menu,
    this.onEditPrice,
    this.onPurchase,
  });

  static const _gold = Color(0xFFFFD68B);
  static const _ivory = Color(0xFFFFF4DE);
  final PremiumIdListing listing;
  final Widget? menu;
  final VoidCallback? onEditPrice;
  final VoidCallback? onPurchase;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    final price = listing.price == 0 ? 'مجاني' : '${listing.price} كونز';
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xBC161218), Color(0xE2050508), Color(0xBE211A20)],
            ),
            border: Border.all(color: const Color(0x70EFD7A7)),
            borderRadius: radius,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPurchase,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                child: Column(
                  children: [
                    Row(
                      textDirection: TextDirection.rtl,
                      children: [
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(0xFF7D1437),
                            borderRadius: BorderRadius.all(Radius.circular(7)),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 6,
                            ),
                            child: Text(
                              'ID',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                color: _ivory,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Semantics(
                            label: listing.displayId,
                            excludeSemantics: true,
                            child: FittedBox(
                              alignment: Alignment.centerRight,
                              fit: BoxFit.scaleDown,
                              child: PremiumIdInk(
                                id: listing.displayId,
                                style: listing.style == 'ember'
                                    ? 'pearl'
                                    : listing.style,
                                size: 25,
                                animate: false,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (listing.priceSar > 0) Text('${listing.priceSar} ر.س', style: const TextStyle(color: Color(0xFF55E3CD), fontWeight: FontWeight.bold)),
                    if (listing.rewardCoins > 0) Text('+${listing.rewardCoins} كونز', style: const TextStyle(color: _gold, fontSize: 12)),
                    if (listing.rewardVip > 0) Text('+${listing.rewardVip} VIP', style: const TextStyle(color: Color(0xFF55E3CD), fontSize: 12)),
                    if (listing.badge.isNotEmpty) Text(listing.badge, style: const TextStyle(color: _ivory, fontSize: 12)),
                    const SizedBox(height: 10),
                    const SizedBox(
                      height: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0x398D6329),
                              Color(0xFFE6B75F),
                              Color(0x398D6329),
                            ],
                          ),
                        ),
                        child: SizedBox.expand(),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: onEditPrice,
                            child: Tooltip(
                              message:
                                  onEditPrice == null ? price : 'تحديد السعر',
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 44,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.monetization_on,
                                      color: _gold,
                                      size: 17,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: FittedBox(
                                        alignment: AlignmentDirectional
                                            .centerStart
                                            .resolve(
                                          Directionality.of(context),
                                        ),
                                        fit: BoxFit.scaleDown,
                                        child: Text(price,
                                            maxLines: 1,
                                            style: const TextStyle(
                                                color: _gold,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700)),
                                      ),
                                    ),
                                    if (onEditPrice != null)
                                      const Icon(
                                        Icons.edit_outlined,
                                        color: _gold,
                                        size: 14,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (menu != null)
                          SizedBox(width: 40, child: menu)
                        else if (onPurchase != null)
                          const Icon(
                            Icons.arrow_back_ios_new,
                            color: _ivory,
                            size: 12,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ListingEditor extends StatefulWidget {
  const _ListingEditor({this.current, this.priceOnly = false});

  final PremiumIdListing? current;
  final bool priceOnly;

  @override
  State<_ListingEditor> createState() => _ListingEditorState();
}

class _ListingEditorState extends State<_ListingEditor> {
  final _form = GlobalKey<FormState>();
  late String _style = widget.current?.style ?? 'ember';

  Future<void> _chooseColor() async {
    final id = _id.text.trim();
    final style = await choosePremiumIdColor(
      context,
      id: id.isEmpty ? '2222282' : id,
      current: _style,
    );
    if (mounted && style != null) setState(() => _style = style);
  }

  late final _id = TextEditingController(text: widget.current?.displayId);
  late final _price = TextEditingController(
    text: widget.current?.price.toString(),
  );

  late final _sar = TextEditingController(text: (widget.current?.priceSar ?? 0).toString());
  late final _reward = TextEditingController(text: (widget.current?.rewardCoins ?? 0).toString());
  late final _vip = TextEditingController(text: (widget.current?.rewardVip ?? 0).toString());
  late final _badge = TextEditingController(text: widget.current?.badge ?? '');
  late String _badgeImage = widget.current?.badgeImage ?? '';
  bool _pickingBadge = false;

  Future<void> _pickBadge() async {
    if (_pickingBadge) return;
    setState(() => _pickingBadge = true);
    try {
      final bytes = await pickRoomPhoto(maxInputBytes: 8 * 1024 * 1024);
      if (mounted && bytes != null) setState(() => _badgeImage = base64Encode(bytes));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر تجهيز صورة الشارة.')));
    } finally {
      if (mounted) setState(() => _pickingBadge = false);
    }
  }

  int? _number(String value) => int.tryParse(value.trim().replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (digit) {
    final code = digit[0]!.codeUnitAt(0);
    return (code - (code >= 0x6f0 ? 0x6f0 : 0x660)).toString();
  }));

  Widget _numberField(TextEditingController controller, String label, IconData icon) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, color: const Color(0xFF55E3CD))),
    validator: (value) {
      final n = _number(value ?? '');
      return n == null || n < 0 || n > PremiumIdStore.maxPrice ? 'أدخل رقمًا صحيحًا.' : null;
    },
  );

  int? get _coins => int.tryParse(
        _price.text.trim().replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (digit) {
          final code = digit[0]!.codeUnitAt(0);
          return (code - (code >= 0x6f0 ? 0x6f0 : 0x660)).toString();
        }),
      );

  @override
  void dispose() {
    _id.dispose();
    _price.dispose();
    _sar.dispose();
    _reward.dispose();
    _vip.dispose();
    _badge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: const Color(0xFF101B20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFF388C80))),
        titleTextStyle: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        title: Text(
          widget.priceOnly
              ? 'تحديد السعر'
              : widget.current == null
                  ? 'عرض آيدي مميز'
                  : 'تعديل عرض الآيدي',
        ),
        content: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _id,
                  readOnly: widget.current != null,
                  maxLength: 24,
                  decoration: const InputDecoration(labelText: 'الآيدي المميز'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'اكتب الآيدي أولًا.'
                      : null,
                ),
                if (!widget.priceOnly)
                  OutlinedButton.icon(
                    onPressed: _chooseColor,
                    icon: const Icon(Icons.palette_outlined),
                    label: Text(premiumIdColorName(_style)),
                  ),
                TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'السعر بالكونز · صفر للمجاني',
                  ),
                  validator: (_) {
                    final price = _coins;
                    return price == null ||
                            price < 0 ||
                            price > PremiumIdStore.maxPrice
                        ? 'أدخل سعرًا صحيحًا.'
                        : null;
                  },
                ),
                _numberField(_sar, 'السعر بالريال السعودي', Icons.payments_outlined),
                const SizedBox(height: 12),
                const Text('مزايا الآيدي المميز', style: TextStyle(color: Color(0xFF55E3CD), fontWeight: FontWeight.bold)),
                _numberField(_reward, 'مكافأة كوينز فورية', Icons.monetization_on_outlined),
                _numberField(_vip, 'نقاط VIP', Icons.workspace_premium_outlined),
                Row(children: [
                  Expanded(child: TextFormField(controller: _badge, maxLength: 60, decoration: const InputDecoration(labelText: 'اسم الشارة', prefixIcon: Icon(Icons.verified_outlined, color: Color(0xFF55E3CD))), validator: (v) => _badgeImage.isNotEmpty && (v ?? '').trim().isEmpty ? 'اكتب اسم الشارة' : null)),
                  IconButton(tooltip: 'رفع شعار من جهازك', onPressed: _pickingBadge ? null : _pickBadge, icon: const Icon(Icons.add_photo_alternate_outlined, color: Color(0xFF55E3CD))),
                  if (_badgeImage.isNotEmpty) ...[
                    Image.memory(base64Decode(_badgeImage), width: 36, height: 36, fit: BoxFit.contain, errorBuilder: (_, error, stackTrace) => const Icon(Icons.broken_image_outlined)),
                    IconButton(tooltip: 'إزالة الشعار', onPressed: () => setState(() => _badgeImage = ''), icon: const Icon(Icons.close)),
                  ],
                ]),
                const Text('الدفع بالريال غير مفعّل حاليًا.', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (!_pickingBadge && _form.currentState?.validate() == true) {
                Navigator.pop(context, (
                  displayId: _id.text.trim(),
                  price: _coins!,
                  style: _style,
                  priceSar: _number(_sar.text)!,
                  rewardCoins: _number(_reward.text)!,
                  rewardVip: _number(_vip.text)!,
                  badge: _badge.text.trim(),
                  badgeImage: _badgeImage,
                ));
              }
            },
            child: const Text('حفظ العرض'),
          ),
        ],
      );
}

class PremiumIdLabel extends StatefulWidget {
  const PremiumIdLabel({
    super.key,
    required this.uid,
    required this.fallback,
    this.aliasStream,
    this.vipColor,
  });

  final String uid;
  final Widget fallback;
  final Color? vipColor;
  final Stream<PremiumIdAlias?>? aliasStream;

  @override
  State<PremiumIdLabel> createState() => _PremiumIdLabelState();
}

class _PremiumIdLabelState extends State<PremiumIdLabel> {
  late Stream<PremiumIdAlias?> _alias = _watchAlias();

  Stream<PremiumIdAlias?> _watchAlias() =>
      widget.aliasStream ?? const PremiumIdStore().watchAlias(widget.uid);

  @override
  void didUpdateWidget(covariant PremiumIdLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.aliasStream != widget.aliasStream) {
      _alias = _watchAlias();
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PremiumIdAlias?>(
        key: ValueKey(widget.uid),
        stream: _alias,
        builder: (context, snapshot) {
          final alias = snapshot.data;
          if (alias == null &&
              (snapshot.connectionState == ConnectionState.waiting ||
                  snapshot.hasError)) {
            return const SizedBox.shrink();
          }
          final color = widget.vipColor;
          final id =
              alias == null ? widget.fallback : PremiumIdBadge(alias: alias);
          if (color == null) return id;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: color.withValues(alpha: .14),
              border: Border.all(color: color.withValues(alpha: .65)),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: id,
            ),
          );
        },
      );
}

class PremiumIdBadge extends StatelessWidget {
  const PremiumIdBadge({super.key, required this.alias});

  final PremiumIdAlias alias;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'نسخ الآيدي المميز',
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => Clipboard.setData(ClipboardData(text: alias.displayId)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              textDirection: TextDirection.rtl,
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: premiumIdColors(alias.style)
                        .first
                        .withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    child: PremiumIdInk(
                      id: 'ID',
                      style: alias.style,
                      size: 10,
                      animate: false,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: PremiumIdInk(id: alias.displayId, style: alias.style),
                ),
                const SizedBox(width: 5),
                const Icon(Icons.copy_outlined,
                    size: 13, color: Colors.white54),
              ],
            ),
          ),
        ),
      );
}

class OwnerPremiumIdColor extends StatefulWidget {
  const OwnerPremiumIdColor({super.key, required this.uid});

  final String uid;

  @override
  State<OwnerPremiumIdColor> createState() => _OwnerPremiumIdColorState();
}

class _OwnerPremiumIdColorState extends State<OwnerPremiumIdColor> {
  final _service = const PremiumIdStore();
  late final _alias = _service.watchAlias(widget.uid);
  bool _busy = false;

  Future<void> _edit(PremiumIdAlias alias) async {
    final style = await choosePremiumIdColor(
      context,
      id: alias.displayId,
      current: alias.style,
    );
    if (style == null || !mounted) return;
    setState(() => _busy = true);
    String message;
    try {
      await _service.setAliasStyle(widget.uid, alias, style);
      message = 'تم تغيير لون الآيدي.';
    } catch (error) {
      message = error is StateError ? error.message : 'تعذّر تغيير لون الآيدي.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PremiumIdAlias?>(
        stream: _alias,
        builder: (context, snapshot) {
          final alias = snapshot.data;
          if (alias == null) return const SizedBox.shrink();
          return ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('تغيير لون الآيدي المفعّل'),
            subtitle: PremiumIdInk(id: alias.displayId, style: alias.style),
            onTap: _busy ? null : () => _edit(alias),
          );
        },
      );
}
