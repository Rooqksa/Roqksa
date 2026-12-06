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

  test('VIP automatically wears a frame until the member removes it', () {
    expect(VipService.wearsFrame({'chargeVipLevel': 2}), isTrue);
    expect(VipService.wearsFrame({'vipLevel': 2}), isTrue);
    expect(VipService.wearsFrame({
      'chargeVipLevel': 2, 'vipFrameEquipped': false,
    }), isFalse);
    expect(VipService.wearsFrame({'vipFrameEquipped': true}), isFalse);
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
