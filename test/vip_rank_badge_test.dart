// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/widgets/vip_color.dart';
import 'package:roqksa/widgets/vip_chat_style.dart';
import 'package:roqksa/services/vip_service.dart';

void main() {
  testWidgets('all 17 glass badges show their rank without emblems', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 280,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var level = 1; level <= 17; level++)
                VipRankBadge(
                  level: level,
                  color: level.isEven ? Colors.black : Colors.white,
                ),
            ],
          ),
        ),
      ),
    ));

    for (var level = 1; level <= 17; level++) {
      expect(find.text('VIP $level'), findsOneWidget);
    }
    expect(find.byType(Icon), findsNothing);
    expect(find.byType(ShaderMask), findsNWidgets(17));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the compact mic badge keeps the full accessible rank', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 62,
            height: 17,
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                VipRankBadge(level: 17, color: Colors.amber, compact: true),
                Flexible(
                  child: Text(
                    'اسم عضو طويل',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('V17'), findsOneWidget);
    expect(tester.widget<Text>(find.text('V17')).semanticsLabel, 'VIP 17');
    expect(tester.takeException(), isNull);
  });

  test('VIP frames follow approved charging and respect member opt-out', () {
    const profile = {'chargeVipLevel': 5, 'vipLevel': 17};
    expect(VipService.levelOf(profile), 17);
    expect(VipService.chargedLevelOf(profile), 5);
    expect(VipService.equippedFrameLevelOf(profile), 5);
    expect(VipService.equippedFrameLevelOf({'chargeVipLevel': 17}), 17);
    expect(VipService.equippedFrameLevelOf({'vipLevel': 5}), isNull);
    expect(VipService.equippedFrameLevelOf({'vipFrameEquipped': true}), isNull);
    expect(
      VipService.equippedFrameLevelOf({...profile, 'vipFrameEquipped': false}),
      isNull,
    );
  });

  testWidgets('VIP chat decorations fit in a compact room layout', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 240,
          child: Row(
            children: [
              VipChatAvatarFrame(
                level: 17,
                color: Colors.blue,
                child: CircleAvatar(radius: 16),
              ),
              Expanded(
                child: VipChatBubble(
                  level: 17,
                  color: Colors.blue,
                  text: 'رسالة تظهر داخل فقاعة الدردشة الخاصة بالمستوى',
                ),
              ),
            ],
          ),
        ),
      ),
    ));
    expect(find.textContaining('فقاعة الدردشة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
