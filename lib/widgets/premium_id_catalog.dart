// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/premium_id_store.dart';
import 'premium_id_color.dart';

class PremiumIdCatalog extends StatefulWidget {
  const PremiumIdCatalog({
    super.key,
    this.owner = false,
    this.hasAlias = false,
  });

  final bool owner;
  final bool hasAlias;

  @override
  State<PremiumIdCatalog> createState() => _PremiumIdCatalogState();
}

class _PremiumIdCatalogState extends State<PremiumIdCatalog> {
  final _service = const PremiumIdStore();
  late final _listings = _service.watchListings();
  bool _busy = false;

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

  Future<void> _edit([PremiumIdListing? current]) async {
    final listing = await showDialog<PremiumIdListing>(
      context: context,
      builder: (_) => _ListingEditor(current: current),
    );
    if (listing == null) return;
    await _apply(() => _service.list(listing), 'تم حفظ عرض الآيدي في المتجر.');
  }

  Future<void> _purchase(PremiumIdListing listing) async {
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

  @override
  Widget build(BuildContext context) => StreamBuilder<List<PremiumIdListing>>(
    stream: _listings,
    builder: (context, snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.owner)
          FilledButton.icon(
            onPressed: _busy ? null : _edit,
            icon: const Icon(Icons.add),
            label: const Text('عرض آيدي في المتجر'),
          )
        else if (widget.hasAlias)
          const ListTile(title: Text('حسابك لديه آيدي مميز بالفعل.')),
        if (snapshot.hasError)
          const ListTile(title: Text('تعذّر تحميل عروض الآيديات.'))
        else if (!snapshot.hasData)
          const LinearProgressIndicator()
        else if (snapshot.data!.isEmpty)
          const ListTile(title: Text('لا توجد آيديات مميزة معروضة حاليًا.'))
        else
          for (final listing in snapshot.data!)
            Card(
              child: ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: PremiumIdInk(
                  id: listing.displayId,
                  style: listing.style,
                  animate: false,
                ),
                subtitle: Text(
                  listing.price == 0 ? 'مجاني' : '${listing.price} كونز',
                ),
                trailing: widget.owner
                    ? PopupMenuButton<String>(
                        enabled: !_busy,
                        tooltip: 'إدارة عرض الآيدي',
                        onSelected: (action) {
                          if (action == 'edit') {
                            _edit(listing);
                          } else {
                            _apply(
                              () => _service.unlist(listing.displayId),
                              'تمت إزالة الآيدي من المتجر.',
                            );
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('تعديل السعر واللون'),
                          ),
                          PopupMenuItem(
                            value: 'unlist',
                            child: Text('إزالة من المتجر'),
                          ),
                        ],
                      )
                    : FilledButton(
                        onPressed: _busy || widget.hasAlias
                            ? null
                            : () => _purchase(listing),
                        child: Text(listing.price == 0 ? 'تفعيل' : 'شراء'),
                      ),
              ),
            ),
      ],
    ),
  );
}

class _ListingEditor extends StatefulWidget {
  const _ListingEditor({this.current});

  final PremiumIdListing? current;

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.current == null ? 'عرض آيدي مميز' : 'تعديل عرض الآيدي'),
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
          if (_form.currentState?.validate() == true) {
            Navigator.pop(context, (
              displayId: _id.text.trim(),
              price: _coins!,
              style: _style,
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
      if (alias == null && (snapshot.connectionState == ConnectionState.waiting ||
          snapshot.hasError)) {
        return const SizedBox.shrink();
      }
      final color = widget.vipColor;
      final id = alias == null ? widget.fallback : PremiumIdBadge(alias: alias);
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
                color: premiumIdColors(alias.style).first
                    .withValues(alpha: .18),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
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
            const Icon(Icons.copy_outlined, size: 13, color: Colors.white54),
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
