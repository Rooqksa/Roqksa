// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/coin_top_up_service.dart';
import '../services/room_gift_catalog.dart';
import '../services/room_gift_service.dart';
import 'room_gift_art.dart';
import 'room_member_avatar.dart';

typedef RoomGiftRecipient = ({String uid, String name, String? photoUrl});

enum _GiftTab {
  all('الكل'),
  flowers('الورد'),
  celebrations('المناسبات'),
  luxury('الفاخرة'),
  tribes('قبائل'),
  symbolic('الرمزية');

  const _GiftTab(this.label);
  final String label;

  bool includes(RoomGiftDesign gift) => switch (this) {
        all => true,
        flowers => gift.effect == GiftEffect.bloom,
        tribes => gift.tribal,
        celebrations => !gift.tribal &&
            const {
              GiftEffect.float,
              GiftEffect.kiss,
              GiftEffect.open,
              GiftEffect.cheer,
              GiftEffect.spark,
              GiftEffect.drum,
              GiftEffect.pour,
            }.contains(gift.effect),
        luxury => const {
            GiftEffect.drive,
            GiftEffect.launch,
            GiftEffect.crown,
            GiftEffect.castle,
            GiftEffect.throne,
            GiftEffect.chime,
            GiftEffect.dragon,
            GiftEffect.coin,
          }.contains(gift.effect),
        symbolic => false,
      };
}

class RoomGiftSheet extends StatefulWidget {
  const RoomGiftSheet({
    super.key,
    required this.recipients,
    required this.initialRecipient,
    required this.senderUid,
    required this.prices,
    required this.soundEnabled,
    required this.onToggleSound,
    required this.onSendSymbol,
    required this.onSendGift,
  });

  static const background = Color(0xFF211521);
  static const _surface = Color(0xFF352337);
  static const _accent = Color(0xFFFFBC94);
  static const _ink = Color(0xFFFFF3ED);
  static const _muted = Color(0xFFD0B6C8);

  final List<RoomGiftRecipient> recipients;
  final String? initialRecipient;
  final String? senderUid;
  final Stream<Map<int, int>>? prices;
  final bool soundEnabled;
  final bool Function() onToggleSound;
  final void Function(String symbol, String? recipient) onSendSymbol;
  final Future<void> Function(
    RoomGiftDesign gift,
    int price,
    List<RoomGiftRecipient> recipients,
  ) onSendGift;

  @override
  State<RoomGiftSheet> createState() => _RoomGiftSheetState();
}

class _RoomGiftSheetState extends State<RoomGiftSheet> {
  late String? _recipientUid = widget.initialRecipient;
  late bool _soundEnabled = widget.soundEnabled;
  _GiftTab _tab = _GiftTab.all;
  int? _selectedGift;
  bool _confirming = false;
  bool _sendToAll = false;

  RoomGiftRecipient? get _recipient => widget.recipients
      .where((member) => member.uid == _recipientUid)
      .firstOrNull;

  Future<void> _send(
    RoomGiftDesign gift,
    int price,
    List<RoomGiftRecipient> targets,
  ) async {
    setState(() => _confirming = true);
    try {
      await widget.onSendGift(gift, price, targets);
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.senderUid;
    return uid == null
        ? _sheet(context, null, null)
        : _GiftWallet(key: ValueKey(uid), uid: uid, builder: _sheet);
  }

  Widget _sheet(BuildContext context, int? balance, String? walletLabel) {
    final hasCatalog = widget.prices != null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: RoomGiftSheet._ink),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'هدايا الغرفة',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (hasCatalog)
                      IconButton(
                        tooltip: _soundEnabled
                            ? 'كتم صوت الهدايا'
                            : 'تشغيل صوت الهدايا',
                        color: RoomGiftSheet._muted,
                        icon: Icon(
                          _soundEnabled
                              ? Icons.volume_up_outlined
                              : Icons.volume_off_outlined,
                        ),
                        onPressed: () => setState(
                          () => _soundEnabled = widget.onToggleSound(),
                        ),
                      ),
                    IconButton(
                      tooltip: 'إغلاق الهدايا',
                      color: RoomGiftSheet._muted,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              if (hasCatalog) ...[_recipients(), _tabs()],
              const Divider(height: 1, color: RoomGiftSheet._surface),
              Expanded(
                child: !hasCatalog || _tab == _GiftTab.symbolic
                    ? _symbolGrid()
                    : StreamBuilder(
                        stream: widget.prices,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const Center(
                              child: Text('تعذر تحميل أسعار الهدايا.'),
                            );
                          }
                          final prices = snapshot.data;
                          if (prices == null) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: RoomGiftSheet._accent,
                              ),
                            );
                          }
                          return _catalogGrid(prices, balance);
                        },
                      ),
              ),
              if (walletLabel != null)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 2),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: RoomGiftSheet._surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: _CoinLabel(walletLabel),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recipients() {
    final members = widget.recipients;
    if (members.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Text(
          'تحتاج عضوًا حاضرًا في الغرفة لإرسال هدية.',
          style: TextStyle(color: RoomGiftSheet._muted, fontSize: 12),
        ),
      );
    }
    return SizedBox(
      height: 54 + MediaQuery.textScalerOf(context).scale(11),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemCount: members.length + (_tab == _GiftTab.symbolic ? 0 : 1),
        itemBuilder: (context, index) {
          if (_tab != _GiftTab.symbolic && index == 0) {
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Center(
                child: ChoiceChip(
                  label: Text('الجميع (${members.length})'),
                  selected: _sendToAll,
                  selectedColor: RoomGiftSheet._surface,
                  showCheckmark: false,
                  side: BorderSide(
                    color: _sendToAll
                        ? RoomGiftSheet._accent
                        : RoomGiftSheet._muted,
                  ),
                  onSelected: (_) => setState(() => _sendToAll = true),
                ),
              ),
            );
          }
          final member = members[index - (_tab == _GiftTab.symbolic ? 0 : 1)];
          final selected = !_sendToAll && member.uid == _recipientUid;
          return Semantics(
            selected: selected,
            button: true,
            label: 'إهداء إلى ${member.name}',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() {
                _sendToAll = false;
                _recipientUid = member.uid;
              }),
              child: SizedBox(
                width: 66,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? RoomGiftSheet._accent
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: RoomMemberAvatar(url: member.photoUrl, radius: 18),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      member.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: selected
                            ? RoomGiftSheet._accent
                            : RoomGiftSheet._muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tabs() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: Row(
          children: [
            for (final tab in _GiftTab.values)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(tab.label),
                  selected: _tab == tab,
                  showCheckmark: false,
                  backgroundColor: RoomGiftSheet.background,
                  selectedColor: RoomGiftSheet._surface,
                  side: BorderSide(
                    color: _tab == tab
                        ? RoomGiftSheet._accent
                        : Colors.transparent,
                  ),
                  labelStyle: TextStyle(
                    color: _tab == tab
                        ? RoomGiftSheet._accent
                        : RoomGiftSheet._muted,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) => setState(() {
                    _tab = tab;
                    if (tab == _GiftTab.symbolic) _sendToAll = false;
                  }),
                ),
              ),
          ],
        ),
      );

  Widget _catalogGrid(Map<int, int> prices, int? balance) {
    final gifts = RoomGiftDesign.gifts.where(_tab.includes).toList();
    final targets = _sendToAll
        ? List<RoomGiftRecipient>.of(widget.recipients)
        : [if (_recipient case final member?) member];
    return _grid(gifts.length, (context, index, artSize) {
      final gift = gifts[index];
      final price = prices[gift.id];
      final total = price == null ? null : price * targets.length;
      final affordable =
          total == 0 || (balance != null && total != null && balance >= total);
      final selected = _selectedGift == gift.id;
      final sendLabel = targets.isEmpty
          ? 'اختر عضوًا'
          : targets.length > 450
              ? 'عدد كبير'
              : total != null && total > 0 && balance == null
                  ? 'الرصيد غير متاح'
                  : !affordable
                      ? 'رصيد غير كافٍ'
                      : 'إرسال';
      return _GiftTile(
        name: gift.name,
        price: _sendToAll && targets.isNotEmpty ? total : price,
        selected: selected,
        art: RoomGiftArt(design: gift, size: artSize),
        onTap: () => setState(() => _selectedGift = gift.id),
        onSend: price == null ||
                targets.isEmpty ||
                targets.length > 450 ||
                !affordable ||
                _confirming
            ? null
            : () => _send(gift, price, targets),
        sendLabel: sendLabel,
      );
    });
  }

  Widget _symbolGrid() =>
      _grid(roomGiftSymbols.length, (context, index, artSize) {
        final symbol = roomGiftSymbols[index];
        return _GiftTile(
          name: roomGiftName(symbol),
          price: 0,
          art: SizedBox.square(
            dimension: artSize,
            child: Center(
              child: Text(symbol, style: TextStyle(fontSize: artSize * .58)),
            ),
          ),
          onTap: () => widget.onSendSymbol(symbol, _recipient?.uid),
        );
      });

  Widget _grid(
    int itemCount,
    Widget Function(BuildContext, int, double) buildItem,
  ) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final artSize =
              ((constraints.maxWidth - 68) / 4).clamp(34.0, 92.0).toDouble();
          return GridView.builder(
            key: ValueKey(_tab),
            itemCount: itemCount,
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisExtent:
                  artSize + 59 + MediaQuery.textScalerOf(context).scale(22),
              mainAxisSpacing: 6,
              crossAxisSpacing: 5,
            ),
            itemBuilder: (context, index) => buildItem(context, index, artSize),
          );
        },
      );
}

class _GiftTile extends StatelessWidget {
  const _GiftTile({
    required this.name,
    required this.price,
    required this.art,
    required this.onTap,
    this.selected = false,
    this.onSend,
    this.sendLabel = 'إرسال',
  });

  final String name;
  final int? price;
  final Widget art;
  final VoidCallback onTap;
  final bool selected;
  final VoidCallback? onSend;
  final String sendLabel;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? RoomGiftSheet._surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? RoomGiftSheet._accent : Colors.transparent,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 6, 3, 3),
            child: Column(
              children: [
                art,
                const SizedBox(height: 3),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, color: RoomGiftSheet._muted),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: _CoinLabel(
                    price == null
                        ? 'غير متاحة'
                        : price == 0
                            ? 'مجانية'
                            : '$price',
                    showCoin: price != null && price! > 0,
                  ),
                ),
                if (selected && price != null)
                  SizedBox(
                    height: 32,
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onSend,
                      style: FilledButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: RoomGiftSheet._accent,
                        foregroundColor: RoomGiftSheet.background,
                        disabledBackgroundColor: RoomGiftSheet.background,
                        disabledForegroundColor: RoomGiftSheet._muted,
                      ),
                      child: Text(
                        sendLabel,
                        maxLines: 1,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _CoinLabel extends StatelessWidget {
  const _CoinLabel(this.label, {this.showCoin = true});

  final String label;
  final bool showCoin;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showCoin) ...[
              const Icon(
                Icons.monetization_on_rounded,
                size: 13,
                color: RoomGiftSheet._accent,
              ),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: RoomGiftSheet._ink,
              ),
            ),
          ],
        ),
      );
}

class _GiftWallet extends StatefulWidget {
  const _GiftWallet({required this.uid, required this.builder, super.key});

  final String uid;
  final Widget Function(BuildContext, int?, String?) builder;

  @override
  State<_GiftWallet> createState() => _GiftWalletState();
}

class _GiftWalletState extends State<_GiftWallet> {
  late final _orders = const CoinTopUpService().watchOwnOrders(widget.uid);
  late final _wallet =
      FirebaseFirestore.instance.doc('wallets/${widget.uid}').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _orders,
        builder: (context, orders) => StreamBuilder(
          stream: _wallet,
          builder: (context, wallet) {
            final credits = orders.data?.fold<int>(
              0,
              (sum, order) =>
                  sum +
                  (order.status == 'approved' && order.isFree
                      ? order.coins
                      : 0),
            );
            final delta = wallet.data?.data()?['spaceCoinDelta'] as int? ?? 0;
            final failed = orders.hasError || wallet.hasError;
            final balance = failed || credits == null || !wallet.hasData
                ? null
                : credits + delta;
            final label = failed
                ? 'الرصيد غير متاح'
                : balance == null
                    ? 'رصيد الكونز …'
                    : 'رصيد الكونز $balance';
            return widget.builder(context, balance, label);
          },
        ),
      );
}
