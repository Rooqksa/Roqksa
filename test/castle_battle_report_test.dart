import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/tribe_world_service.dart';
import 'package:roqksa/widgets/castle_battle_report.dart';

class _MissionSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  @override
  Map<String, dynamic> data() => {
    'target': 'border-castle',
    'mode': 'attack',
    'sentAt': Timestamp.fromDate(DateTime(2026, 12, 17, 15, 10)),
    'units': {'infantry': 100, 'spearmen': 24, 'archers': 16},
    'report': {'food': 91, 'wood': 0, 'stone': 9},
    'victory': true,
    'state': 'resolved',
  };
}

void main() {
  testWidgets('battle dialog shows real loot and dispatched troop totals', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final mission = TribeMarch.fromDoc(_MissionSnapshot());

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => CastleReportDialog(
                  child: CastleBattleReport(
                    mission: mission,
                    attacker: 'قلعتك',
                    defender: 'حامية الحدود',
                  ),
                ),
              ),
              child: const Text('التقارير'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('التقارير'));
    await tester.pumpAndSettle();

    expect(find.text('انتصار في المعركة'), findsOneWidget);
    expect(find.text('حامية الحدود'), findsOneWidget);
    expect(find.text('91'), findsOneWidget);
    expect(find.text('124'), findsOneWidget);
    expect(find.text('خسارة القوة —'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.text('انتصار في المعركة'), findsNothing);
  });
}
