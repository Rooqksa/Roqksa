// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/castle_market_pack_service.dart';

const _cream = Color(0xFFF7E8CD);
const _gold = Color(0xFFBE8A51);
const _brown = Color(0xFF2B1D15);

String _amount(int value) =>
    '$value'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class CastleRechargeView extends StatefulWidget {
  const CastleRechargeView({
    super.key,
    required this.packs,
    required this.balance,
    required this.onBack,
    required this.onWallet,
    required this.onHelp,
    required this.onSubscriptions,
    required this.onOffers,
    required this.onMissions,
    required this.onInventory,
    required this.onBuy,
    required this.canBuy,
    this.busy = false,
    this.onEdit,
  });

  final List<CastleMarketPack> packs;
  final int? balance;
  final VoidCallback onBack,
      onWallet,
      onHelp,
      onSubscriptions,
      onOffers,
      onMissions,
      onInventory;
  final ValueChanged<CastleMarketPack> onBuy;
  final ValueChanged<CastleMarketPack>? onEdit;
  final bool canBuy, busy;

  @override
  State<CastleRechargeView> createState() => _CastleRechargeViewState();
}

class _CastleRechargeViewState extends State<CastleRechargeView> {
  int _category = 0;
  String? _selectedId;

  static const _icons = {
    'food': '🌾',
    'wood': '🪵',
    'stone': '🪨',
    'speedup': '⏱️',
    'shield8': '🛡️',
    'shield24': '🛡️',
    'randomTp': '🎲',
    'exactTp': '📜',
  };

  void _categoryChanged(int category) => setState(() {
    _category = category;
    _selectedId = null;
  });

  @override
  Widget build(BuildContext context) {
    final packs = widget.packs
        .where(
          (pack) => switch (_category) {
            1 =>
              pack.extras.isNotEmpty ||
                  pack.quantity('exactTp') > 0 ||
                  pack.quantity('randomTp') > 0,
            2 =>
              pack.skin.isNotEmpty ||
                  pack.quantity('shield8') > 0 ||
                  pack.quantity('shield24') > 0,
            _ => true,
          },
        )
        .toList(growable: false);
    final selected = packs.indexWhere((pack) => pack.id == _selectedId);
    final index = selected < 0 ? 0 : selected;
    final pack = packs.isEmpty ? null : packs[index];
    final balance = widget.balance;
    return DefaultTextStyle.merge(
      style: const TextStyle(color: _cream, fontWeight: FontWeight.w700),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              Container(
                height: 48,
                color: const Color(0xFF292419),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'رجوع',
                      color: _cream,
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: widget.onBack,
                    ),
                    const Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'مركز الشحن',
                          style: TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'المساعدة',
                      color: _cream,
                      icon: const Icon(Icons.headset_mic_outlined),
                      onPressed: widget.onHelp,
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFF2D421B),
                        foregroundColor: _cream,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: widget.onWallet,
                      child: Text(
                        '🪙 ${balance == null ? '—' : _amount(balance)}',
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(6, 9, 6, 16),
                  children: [
                    _strip([
                      _tile('العروض', widget.onOffers),
                      _tile('الاشتراكات', widget.onSubscriptions),
                      _tile(
                        'باقات الشحن',
                        () => _categoryChanged(0),
                        selected: true,
                      ),
                    ]),
                    const SizedBox(height: 10),
                    _strip([
                      _tile('مكافآت يومية', widget.onMissions, icon: '📜'),
                      _tile(
                        'امتيازات',
                        () => _categoryChanged(2),
                        icon: '👑',
                        selected: _category == 2,
                      ),
                      _tile(
                        'صناديق خاصة',
                        () => _categoryChanged(1),
                        icon: '🧰',
                        selected: _category == 1,
                      ),
                      _tile(
                        'باقات الموارد',
                        () => _categoryChanged(0),
                        icon: '🪙',
                        selected: _category == 0,
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: _panel(),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'باقات سوق القلعة',
                              style: TextStyle(fontSize: 18),
                            ),
                          ),
                          if (pack != null && widget.onEdit != null)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _cream,
                                side: const BorderSide(color: _gold),
                                minimumSize: const Size(58, 32),
                              ),
                              onPressed: () => widget.onEdit!(pack),
                              child: const Text('تعديل'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 7),
                    if (pack == null)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'لا توجد باقات معروضة.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    else ...[
                      _offer(pack, index, packs),
                      const SizedBox(height: 5),
                      for (final item in castlePackQuantities.entries)
                        if (pack.quantity(item.key) > 0)
                          _item(
                            item.value,
                            '× ${_amount(pack.quantity(item.key))}',
                            _icons[item.key]!,
                          ),
                      if (pack.skin.isNotEmpty) _item(pack.skin, '', '🏰'),
                      for (final extra in pack.extras)
                        _item(
                          extra['name'] as String,
                          extra['qty'] as String,
                          '🎁',
                        ),
                    ],
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: _cream),
                      onPressed: widget.onInventory,
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('مخزون باقات القلعة'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _offer(
    CastleMarketPack pack,
    int index,
    List<CastleMarketPack> packs,
  ) {
    final forCoins = pack.currency == 'coins';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 2.6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(5),
                ),
                child: Image.asset(
                  'assets/tribes/castle-recharge-banner.webp',
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 8,
                left: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xD5262C17),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    child: Text('الباقة ${index + 1} / ${packs.length}'),
                  ),
                ),
              ),
              if (packs.length > 1)
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    style: IconButton.styleFrom(
                      foregroundColor: _cream,
                      backgroundColor: const Color(0xC7332D19),
                    ),
                    tooltip: 'الباقة التالية',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() {
                      _selectedId = packs[(index + 1) % packs.length].id;
                    }),
                  ),
                ),
            ],
          ),
        ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF5E2250), Color(0xFF3B1334)],
                ),
                border: Border.symmetric(
                  horizontal: BorderSide(color: Color(0xFF9F6A95)),
                ),
              ),
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white,
                ),
                onPressed: forCoins && widget.canBuy && !widget.busy
                    ? () => widget.onBuy(pack)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 46),
                  child: Text(
                    pack.priceLabel,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: -12,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: -.19,
                  child: Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        colors: [Color(0xFFF22D25), Color(0xFF9B1C1C)],
                      ),
                      border: Border.all(
                        color: const Color(0xFFFF8064),
                        width: 2,
                      ),
                    ),
                    child: Text(
                      forCoins && widget.canBuy ? 'شراء' : 'باقة',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        ColoredBox(
          color: const Color(0xFF211810),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                Text(pack.title, textAlign: TextAlign.center),
                if (!forCoins || !widget.canBuy)
                  Text(
                    forCoins
                        ? 'الشراء لقائد القلعة'
                        : 'الشراء بالريال غير متاح حاليًا',
                    style: const TextStyle(fontSize: 11),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _item(String name, String amount, String icon) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: _panel(),
    child: Row(
      children: [
        Container(
          width: 43,
          height: 43,
          alignment: Alignment.center,
          decoration: _panel(color: const Color(0xFF352817)),
          child: Text(icon, style: const TextStyle(fontSize: 26)),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(name, style: const TextStyle(fontSize: 16))),
        if (amount.isNotEmpty)
          Flexible(
            child: Text(
              amount,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 16),
            ),
          ),
      ],
    ),
  );

  Widget _strip(List<Widget> tiles) => Row(
    children: [
      for (final (index, tile) in tiles.indexed) ...[
        if (index > 0) const SizedBox(width: 4),
        Expanded(child: tile),
      ],
    ],
  );

  BoxDecoration _panel({Color color = _brown}) => BoxDecoration(
    color: color,
    border: Border.all(color: _gold),
    borderRadius: BorderRadius.circular(5),
  );

  Widget _tile(
    String label,
    VoidCallback onTap, {
    String? icon,
    bool selected = false,
  }) => Semantics(
    selected: selected,
    child: Ink(
      height: icon == null ? 37 : 66,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: selected
              ? const [Color(0xFFB5802D), Color(0xFF5B3614)]
              : const [Color(0xFF453125), Color(0xFF20150E)],
        ),
        border: Border.all(color: selected ? const Color(0xFFF4C975) : _gold),
        borderRadius: BorderRadius.circular(5),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null)
                Text(icon, style: const TextStyle(fontSize: 24)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(fontSize: icon == null ? 16 : 12),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
