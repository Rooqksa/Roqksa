// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'convoy_duel_screen.dart';
import 'convoy_prison_screen.dart';
import 'king_armor_screen.dart';

Future<void> openConvoyActions(BuildContext context, {required String tribeId}) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (sheet) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: const Text('اعتراض القافلة بالملك'),
          onTap: () => Navigator.pop(sheet, 'duel'),
        ),
        ListTile(
          title: const Text('نصب كمين لتحرير ملك من القبيلة أو الأصدقاء'),
          onTap: () => Navigator.pop(sheet, 'ambush'),
        ),
        ListTile(
          title: const Text('السجن والفدية'),
          onTap: () => Navigator.pop(sheet, 'prison'),
        ),
        ListTile(
          title: const Text('دروع الملك'),
          onTap: () => Navigator.pop(sheet, 'armor'),
        ),
      ],
    )),
  );
  if (!context.mounted || action == null) return;
  await Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => switch (action) {
      'prison' => const ConvoyPrisonScreen(),
      'armor' => const KingArmorScreen(),
      _ => ConvoyDuelScreen(tribeId: tribeId, ambush: action == 'ambush'),
    },
  ));
}
