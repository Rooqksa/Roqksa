// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/premium_id_store.dart';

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
    await _apply(
      () => _service.list(listing.displayId, listing.price),
      'تم حفظ عرض الآيدي في المتجر.',
    );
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
                title: Text(listing.displayId),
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
                            child: Text('تعديل السعر'),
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
    title: Text(widget.current == null ? 'عرض آيدي مميز' : 'تعديل سعر الآيدي'),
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
            ));
          }
        },
        child: const Text('حفظ العرض'),
      ),
    ],
  );
}

class PremiumIdLabel extends StatefulWidget {
  const PremiumIdLabel({super.key, required this.uid, required this.color});

  final String uid;
  final Color color;

  @override
  State<PremiumIdLabel> createState() => _PremiumIdLabelState();
}

class _PremiumIdLabelState extends State<PremiumIdLabel> {
  late Stream<String?> _alias = const PremiumIdStore().watchAlias(widget.uid);

  @override
  void didUpdateWidget(covariant PremiumIdLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _alias = const PremiumIdStore().watchAlias(widget.uid);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
    stream: _alias,
    builder: (context, snapshot) {
      final alias = snapshot.data;
      if (alias == null || alias.isEmpty) return const SizedBox.shrink();
      return InkWell(
        onTap: () => Clipboard.setData(ClipboardData(text: alias)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            'آيدي مميز · $alias',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: widget.color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    },
  );
}
