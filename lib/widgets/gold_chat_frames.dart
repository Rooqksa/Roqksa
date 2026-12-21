// ignore_for_file: deprecated_member_use

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/chat_frame_catalog.dart';
import '../services/friends_service.dart';
import 'page_colors.dart';

class GoldChatFrame extends StatelessWidget {
  const GoldChatFrame({super.key, required this.id, this.text});

  final int id;
  final String? text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 310),
    child: AspectRatio(
      aspectRatio: 320 / 151,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            ChatFrameCatalog.artwork(id),
            fit: BoxFit.fill,
            excludeFromSemantics: true,
          ),
          if (text case final value?)
            Padding(
              padding: const EdgeInsets.fromLTRB(31, 27, 39, 21),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      value,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class GoldChatFramePicker extends StatefulWidget {
  const GoldChatFramePicker({super.key, required this.uid, this.vipLevel});

  final String uid;
  final int? vipLevel;

  @override
  State<GoldChatFramePicker> createState() => _GoldChatFramePickerState();
}

class _GoldChatFramePickerState extends State<GoldChatFramePicker> {
  final _service = const ChatFrameCatalog();
  late final _listings = _service.watchListings();
  late final _gifts = _service.watchGifts(widget.uid);
  late final _purchases = _service.watchPurchases(widget.uid);
  late final _equipped = _service.watchEquipped(widget.uid);
  bool _busy = false;

  Future<void> _select(int? id, String source) async {
    setState(() => _busy = true);
    try {
      if (id == null) {
        await _service.unequip(widget.uid);
      } else {
        await _service.equip(widget.uid, id, source);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تغيير إطار الرسائل.')),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buy(int id, int price) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (price > 0) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text('شراء إطار $id'),
            content: Text('هل تريد شراء الإطار مقابل $price كونز؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('شراء'),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
      }
      await _service.purchase(widget.uid, id, price);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أضيف الإطار إلى مقتنياتك. تقدر تفعّله الآن.'),
        ),
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'تعذّر إكمال الشراء. حاول مرة أخرى.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) return const SizedBox.shrink();
    return StreamBuilder(
      stream: _listings,
      builder: (context, listings) => StreamBuilder(
        stream: _gifts,
        builder: (context, gifts) => StreamBuilder(
          stream: _purchases,
          builder: (context, purchases) => StreamBuilder(
            stream: _equipped,
            builder: (context, equipped) {
              final owned = gifts.data ?? const <int>{};
              final purchased = purchases.data ?? const <int>{};
              final cards =
                  <
                    ({
                      int id,
                      String source,
                      bool allowed,
                      String label,
                      int? price,
                    })
                  >[];
              for (var id = 1; id <= ChatFrameCatalog.count; id++) {
                final listing = listings.data?[id];
                if (owned.contains(id)) {
                  cards.add((
                    id: id,
                    source: 'gift',
                    allowed: true,
                    label: 'هدية خاصة',
                    price: null,
                  ));
                } else if (purchased.contains(id)) {
                  cards.add((
                    id: id,
                    source: 'purchase',
                    allowed: true,
                    label: 'ضمن مقتنياتك',
                    price: null,
                  ));
                } else if (listing?.visible == true &&
                    listing!.placement ==
                        (widget.vipLevel == null
                            ? ChatFramePlacement.store
                            : ChatFramePlacement.vip)) {
                  final vip = widget.vipLevel;
                  cards.add((
                    id: id,
                    source: listing.placement.name,
                    allowed: vip == null || vip >= listing.level,
                    label: vip == null
                        ? (listing.price == 0
                              ? 'مجاني'
                              : '${listing.price} كونز')
                        : 'VIP ${listing.level} فأعلى',
                    price: vip == null ? listing.price : null,
                  ));
                }
              }
              if (cards.isEmpty && equipped.data == null)
                return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ListTile(title: Text('إطارات الرسائل الذهبية')),
                  for (final card in cards)
                    Card(
                      child: Column(
                        children: [
                          GoldChatFrame(id: card.id, text: 'مرحبًا'),
                          ListTile(
                            title: Text('إطار ${card.id}'),
                            subtitle: Text(card.label),
                            trailing: TextButton(
                              onPressed:
                                  _busy ||
                                      !card.allowed ||
                                      (equipped.data?.id == card.id &&
                                          equipped.data?.source == card.source)
                                  ? null
                                  : () {
                                      final price = card.price;
                                      if (price == null) {
                                        _select(card.id, card.source);
                                      } else {
                                        _buy(card.id, price);
                                      }
                                    },
                              child: Text(
                                equipped.data?.id == card.id &&
                                        equipped.data?.source == card.source
                                    ? 'مفعّل'
                                    : card.price == null
                                    ? 'تفعيل'
                                    : card.price == 0
                                    ? 'اقتناء'
                                    : 'شراء',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (equipped.data != null)
                    TextButton(
                      onPressed: _busy ? null : () => _select(null, ''),
                      child: const Text('إلغاء تفعيل الإطار الذهبي'),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class GoldChatFrameAdmin extends StatefulWidget {
  const GoldChatFrameAdmin({super.key});

  @override
  State<GoldChatFrameAdmin> createState() => _GoldChatFrameAdminState();
}

class _GoldChatFrameAdminState extends State<GoldChatFrameAdmin> {
  final _service = const ChatFrameCatalog();
  late final _listings = _service.watchListings();

  Future<void> _manage(int id, ChatFrameListing current) async {
    var visible = current.visible;
    var placement = current.placement;
    var level = current.level;
    var member = '';
    int? price = current.price;
    final result =
        await showDialog<({ChatFrameListing listing, String member})>(
          context: context,
          builder: (dialog) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              scrollable: true,
              title: Text('إطار الرسائل $id'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GoldChatFrame(id: id, text: 'مرحبًا'),
                  SwitchListTile(
                    title: const Text('إظهار للأعضاء في القسم المختار'),
                    value: visible,
                    onChanged: (value) => setDialogState(() => visible = value),
                  ),
                  DropdownButton<ChatFramePlacement>(
                    value: placement,
                    isExpanded: true,
                    items: [
                      for (final value in ChatFramePlacement.values)
                        DropdownMenuItem(
                          value: value,
                          child: Text(value.label),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null)
                        setDialogState(() => placement = value);
                    },
                  ),
                  if (placement == ChatFramePlacement.store)
                    TextFormField(
                      initialValue: '${price ?? current.price}',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[0-9٠-٩۰-۹]'),
                        ),
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'السعر بالكونز',
                        helperText: 'اكتب ٠ للإطار المجاني',
                      ),
                      onChanged: (value) => setDialogState(() {
                        var digits = value;
                        for (var i = 0; i < 10; i++) {
                          digits = digits
                              .replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i')
                              .replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
                        }
                        final entered = int.tryParse(digits);
                        price = entered != null && entered <= 1000000000
                            ? entered
                            : null;
                      }),
                    ),
                  if (placement == ChatFramePlacement.vip)
                    DropdownButton<int>(
                      value: level,
                      isExpanded: true,
                      items: [
                        for (var i = 1; i <= 19; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text('VIP $i فأعلى'),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setDialogState(() => level = value);
                      },
                    ),
                  TextField(
                    onChanged: (value) => member = value,
                    decoration: const InputDecoration(
                      labelText: 'آيدي العضو للإهداء (اختياري)',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed:
                      placement == ChatFramePlacement.store && price == null
                      ? null
                      : () => Navigator.pop(dialog, (
                          listing: ChatFrameListing(
                            visible: visible,
                            placement: placement,
                            level: level,
                            price: price ?? current.price,
                          ),
                          member: member.trim(),
                        )),
                  child: const Text('حفظ'),
                ),
              ],
            ),
          ),
        );
    if (!mounted ||
        result == null ||
        PageColorsScope.of(context)?.isOwner != true)
      return;
    try {
      String? uid;
      if (result.member.isNotEmpty) {
        final profile = await FriendsService().findByMemberId(result.member);
        uid = profile['uid'] as String?;
        if (uid == null || uid.isEmpty) throw StateError('Account missing');
      }
      await _service.configure(id, result.listing, recipient: uid);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uid == null
                  ? 'تم حفظ إعدادات الإطار.'
                  : 'تم حفظ الإطار وإهداؤه للعضو.',
            ),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر إكمال العملية. تحقق من آيدي العضو والاتصال.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (PageColorsScope.of(context)?.isOwner != true) {
      return const Scaffold(
        body: Center(child: Text('هذا الخيار للمالك فقط.')),
      );
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إدارة إطارات الرسائل الذهبية')),
        body: StreamBuilder(
          stream: _listings,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return const Center(child: Text('تعذّر تحميل الإطارات.'));
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            return GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 245,
                mainAxisExtent: 150,
              ),
              itemCount: ChatFrameCatalog.count,
              itemBuilder: (context, index) {
                final id = index + 1;
                final listing = snapshot.data![id] ?? const ChatFrameListing();
                final shown =
                    listing.visible &&
                    listing.placement != ChatFramePlacement.private;
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _manage(id, listing),
                    child: Column(
                      children: [
                        Expanded(child: GoldChatFrame(id: id)),
                        Text(
                          'إطار $id · ${shown ? listing.placement.label : 'مخفي'}',
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
