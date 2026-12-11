// ignore_for_file: deprecated_member_use

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/castle_skin_service.dart';
import '../services/tribe_world_service.dart';

enum CastleSkinsMode {
  store('زينات القلاع'),
  inventory('زينة'),
  admin('إدارة زينات القلاع');

  const CastleSkinsMode(this.title);
  final String title;
}

class CastleSkinsScreen extends StatefulWidget {
  const CastleSkinsScreen({
    super.key,
    required this.mode,
    this.tribeId,
    this.canEquip = false,
  });

  final CastleSkinsMode mode;
  final String? tribeId;
  final bool canEquip;

  @override
  State<CastleSkinsScreen> createState() => _CastleSkinsScreenState();
}

class _CastleSkinsScreenState extends State<CastleSkinsScreen> {
  final _service = const CastleSkinService();
  late final _uid = FirebaseAuth.instance.currentUser?.uid;
  late final _purchases = _uid == null ? null : _service.purchases(_uid);
  late final _listings = _service.listings(
    admin: widget.mode == CastleSkinsMode.admin,
  );
  late final _castle = widget.tribeId == null
      ? null
      : const TribeWorldService().castle(widget.tribeId!);
  bool _busy = false;

  Future<void> _perform(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    String message;
    try {
      await action();
      message = success;
    } catch (error) {
      message = error is StateError
          ? error.message.toString()
          : 'تعذّر إتمام العملية. حاول مرة أخرى.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _price(int value) => value == 0
      ? 'مجانية'
      : '${MaterialLocalizations.of(context).formatDecimal(value)} كونز';

  Future<void> _purchase(CastleSkin skin, int price) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(skin.name),
        content: Text('إضافة هذه الزينة إلى زيناتك · ${_price(price)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(price == 0 ? 'إضافة' : 'تأكيد الشراء'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _perform(
        () => _service.purchase(skin.id, price),
        'أُضيفت الزينة إلى زيناتك.',
      );
    }
  }

  Future<void> _configure(CastleSkin skin, CastleSkinListing? listing) async {
    final input = await showDialog<({bool visible, int price})>(
      context: context,
      builder: (_) => _CastleSkinSettings(skin: skin, listing: listing),
    );
    if (input != null && mounted) {
      await _perform(
        () => _service.configure(skin.id, input.visible, input.price),
        'تم حفظ إعدادات الزينة.',
      );
    }
  }

  Widget _card(
    CastleSkin skin, {
    required String detail,
    required String actionLabel,
    VoidCallback? onPressed,
    bool active = false,
  }) =>
      Card(
        shape: active
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Theme.of(context).colorScheme.primary),
              )
            : null,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: .86,
                child:
                    Image.asset(CastleSkin.preview(skin.id), fit: BoxFit.cover),
              ),
              const SizedBox(height: 6),
              Text('${skin.id} · ${skin.name}', textAlign: TextAlign.center),
              Text(detail, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              FilledButton.tonal(
                onPressed: _busy ? null : onPressed,
                child: Text(actionLabel, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      );

  Widget _grid(List<Widget> tiles, {String? notice}) => LayoutBuilder(
        builder: (context, constraints) {
          final width = ((constraints.maxWidth - 38) / 2).clamp(130.0, 220.0);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(notice, textAlign: TextAlign.center),
                ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tile in tiles)
                    SizedBox(width: width.toDouble(), child: tile),
                ],
              ),
            ],
          );
        },
      );

  Widget _catalog(
    Set<int> purchases,
  ) =>
      StreamBuilder<Map<int, CastleSkinListing>>(
        stream: _listings,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _message('تعذّر تحميل متجر الزينات.');
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final listings = snapshot.data!;
          final admin = widget.mode == CastleSkinsMode.admin;
          final tiles = <Widget>[];
          for (final skin in CastleSkin.store) {
            final listing = listings[skin.id];
            if (admin) {
              tiles.add(
                _card(
                  skin,
                  detail: listing == null
                      ? 'مخفية · بلا سعر'
                      : '${listing.visible ? 'ظاهرة' : 'مخفية'} · ${_price(listing.price)}',
                  actionLabel: 'الإعدادات',
                  onPressed: () => _configure(skin, listing),
                ),
              );
            } else if (listing != null && listing.visible) {
              final owned = purchases.contains(skin.id);
              tiles.add(
                _card(
                  skin,
                  detail: _price(listing.price),
                  actionLabel: owned
                      ? 'مملوكة'
                      : listing.price == 0
                          ? 'إضافة'
                          : 'شراء',
                  onPressed:
                      owned ? null : () => _purchase(skin, listing.price),
                ),
              );
            }
          }
          return tiles.isEmpty
              ? _message('لا توجد زينات معروضة للبيع حاليًا.')
              : _grid(tiles);
        },
      );

  Widget _inventory(Set<int> purchases) {
    if (purchases.isEmpty) return _message('زيناتك المشتراة تظهر هنا.');
    return StreamBuilder<WorldCastle?>(
      stream: _castle,
      builder: (context, snapshot) {
        final castle = snapshot.data;
        final equipped = castle?.equippedSkin;
        final canEquip =
            widget.canEquip && castle != null && !snapshot.hasError;
        return _grid(
          [
            for (final skin in CastleSkin.store)
              if (purchases.contains(skin.id))
                _card(
                  skin,
                  active: equipped == skin.id,
                  detail: equipped == skin.id ? 'مستخدمة' : 'مملوكة',
                  actionLabel: equipped == skin.id ? 'إزالة' : 'استخدام',
                  onPressed: canEquip
                      ? () => _perform(
                            () => _service.equip(
                              skin.id,
                              widget.tribeId!,
                              remove: equipped == skin.id,
                            ),
                            equipped == skin.id
                                ? 'تمت إزالة الزينة.'
                                : 'تم تركيب الزينة.',
                          )
                      : null,
                ),
          ],
          notice: !widget.canEquip
              ? 'تركيب الزينة متاح لقائد القلعة.'
              : snapshot.hasError
                  ? 'تعذّر تحميل مظهر القلعة.'
                  : null,
        );
      },
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: Text(widget.mode.title)),
          body: widget.mode == CastleSkinsMode.admin
              ? _catalog(const {})
              : _uid == null
                  ? _message('سجّل الدخول لعرض الزينات.')
                  : StreamBuilder<Set<int>>(
                      stream: _purchases,
                      builder: (context, snapshot) {
                        if (snapshot.hasError)
                          return _message('تعذّر تحميل زيناتك.');
                        if (!snapshot.hasData) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        final purchases = snapshot.data!;
                        return widget.mode == CastleSkinsMode.inventory
                            ? _inventory(purchases)
                            : _catalog(purchases);
                      },
                    ),
        ),
      );
}

class _CastleSkinSettings extends StatefulWidget {
  const _CastleSkinSettings({required this.skin, required this.listing});

  final CastleSkin skin;
  final CastleSkinListing? listing;

  @override
  State<_CastleSkinSettings> createState() => _CastleSkinSettingsState();
}

class _CastleSkinSettingsState extends State<_CastleSkinSettings> {
  final _form = GlobalKey<FormState>();
  late bool _visible = widget.listing?.visible ?? false;
  late final _price = TextEditingController(
    text: widget.listing?.price.toString() ?? '',
  );

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  int? _readPrice() {
    var text = _price.text.trim();
    const sources = ['٠١٢٣٤٥٦٧٨٩', '۰۱۲۳۴۵۶۷۸۹'];
    for (final source in sources) {
      for (var digit = 0; digit < 10; digit++) {
        text = text.replaceAll(source[digit], '$digit');
      }
    }
    final price = int.tryParse(text);
    return price != null && price >= 0 && price <= 1000000000 ? price : null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.skin.name),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إظهار في المتجر'),
                value: _visible,
                onChanged: (value) => setState(() => _visible = value),
              ),
              TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'السعر بالكونز',
                  helperText: 'اكتب ٠ للعرض المجاني',
                ),
                validator: (_) =>
                    _readPrice() == null ? 'أدخل سعرًا صالحًا.' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(context, (visible: _visible, price: _readPrice()!));
            },
            child: const Text('حفظ'),
          ),
        ],
      );
}
