// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/castle_bag_service.dart';

const castleBagMerchantAsset = 'assets/tribes/castle-bag-merchant.webp';

class CastleBagArt extends StatelessWidget {
  const CastleBagArt({super.key, required this.item});

  final CastleBagItem item;

  static const equipment = [
    'adv_tp',
    'march_speed',
    'adv_march_speed',
    'gold_arrows',
    'war_horn',
    'iron_shackle',
    'adv_recall',
    'adv_tp_shard',
    'march_cap_25',
    'shield_8h',
    'shield_24h',
    'gather_50',
    'atk_20_12h',
    'def_20_12h',
    'anti_scout_24h',
    'camouflage',
  ];

  static const resources = [
    'wood_10k',
    'wood_50k',
    'wood_150k',
    'wheat_10k',
    'wheat_50k',
    'wheat_150k',
    'stone_50k',
    'copper_10',
    'copper_50',
    'copper_100',
    'copper_500',
    'rand_tp',
  ];

  @override
  Widget build(BuildContext context) {
    final id = item.template ?? item.id;
    final resource = resources.indexOf(id);
    final index = resource < 0 ? equipment.indexOf(id) : resource;
    if (index < 0) {
      return Center(
        child: Text(item.icon, style: const TextStyle(fontSize: 24)),
      );
    }
    final rows = resource < 0 ? 4 : 3;
    return FittedBox(
      child: ClipRect(
        child: Align(
          widthFactor: 1 / 4,
          heightFactor: 1 / rows,
          alignment: Alignment(
            (index % 4) * 2 / 3 - 1,
            (index ~/ 4) * 2 / (rows - 1) - 1,
          ),
          child: Image.asset(
            resource < 0
                ? 'assets/tribes/castle-bag-equipment.webp'
                : 'assets/tribes/castle-bag-resources.webp',
            excludeFromSemantics: true,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}
