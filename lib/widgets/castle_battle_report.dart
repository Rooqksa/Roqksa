// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/tribe_city_service.dart';
import '../services/tribe_world_service.dart';

const _gold = Color(0xFFD4A648);
const _goldText = Color(0xFFFFE394);
const _panel = Color(0xFF140F09);
const _muted = Color(0xFFD9C598);

class CastleReportDialog extends StatelessWidget {
  const CastleReportDialog({
    super.key,
    required this.child,
    this.title = 'تقرير المعركة',
  });

  final Widget child;
  final String title;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      constraints: BoxConstraints(
        maxWidth: 440,
        maxHeight: MediaQuery.sizeOf(context).height * .86,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF281F15), Color(0xFF17110B)],
          ),
          border: Border.all(color: _gold, width: 1.5),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 36, offset: Offset(0, 14)),
          ],
        ),
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
            color: const Color(0xFFFFF3D1),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(title, style: _heading.copyWith(fontSize: 16)),
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFFF3D1),
                        side: const BorderSide(color: _gold),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('إغلاق'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(child: SingleChildScrollView(child: child)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

const _heading = TextStyle(color: _goldText, fontWeight: FontWeight.w900);

class CastleBattleReport extends StatelessWidget {
  const CastleBattleReport({
    super.key,
    required this.mission,
    required this.attacker,
    required this.defender,
    this.targetTile,
  });

  final TribeMarch mission;
  final String attacker;
  final String defender;
  final String? targetTile;

  static const _groups = {
    ArmyUnit.infantry: 'المشاة',
    ArmyUnit.cavalry: 'الفرسان',
    ArmyUnit.archers: 'الرماة',
    ArmyUnit.catapults: 'المجانيق',
  };

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final date = mission.sentAt.toLocal();
    String amount(Object? count) =>
        count is int ? localizations.formatDecimal(count) : '—';
    final totals = <ArmyUnit, int>{};
    for (final unit in ArmyUnit.values) {
      totals.update(
        unit.formationType,
        (total) => total + (mission.units[unit.name] ?? 0),
        ifAbsent: () => mission.units[unit.name] ?? 0,
      );
    }

    final paused = mission.recalled || mission.shielded || mission.victory == null;
    final win = mission.victory == true;
    final result = mission.recalled
        ? 'استُدعي الجيش'
        : mission.shielded
        ? 'أوقف درع الحماية الهجوم'
        : mission.victory == null
        ? 'النتيجة غير متاحة'
        : win
        ? 'انتصار في المعركة'
        : 'هزيمة في المعركة';
    final loot = mission.report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Panel(
          color: paused
              ? const Color(0xFF49351C)
              : win
              ? const Color(0xFF28603E)
              : const Color(0xFF6E2922),
          child: Column(
            children: [
              Text(
                result,
                textAlign: TextAlign.center,
                style: _heading.copyWith(fontSize: 18, color: Colors.white),
              ),
              const SizedBox(height: 3),
              Text(
                'وقت الإرسال ${localizations.formatShortDate(date)} · '
                '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
              if (targetTile != null)
                Text(
                  'موقع القلعة الحالي ${targetTile!.replaceAll('-', '، ')}',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _side('المهاجم', attacker)),
              const SizedBox(width: 8),
              Expanded(child: _side('المدافع', defender)),
            ],
          ),
        ),
        const _SectionTitle('الغنائم المكتسبة'),
        Row(
          children: [
            for (final (label, key) in const [
              ('طعام', 'food'),
              ('خشب', 'wood'),
              ('حجر', 'stone'),
              ('حديد', 'iron'),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _Panel(
                    child: Column(
                      children: [
                        Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
                        const SizedBox(height: 3),
                        Text(
                          amount(loot?[key]),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        _SectionTitle('تفصيل قوات المهاجم ($attacker)'),
        _troopTable(totals: totals, amount: amount),
        _SectionTitle('تفصيل قوات المدافع ($defender)'),
        _troopTable(amount: amount),
      ],
    );
  }

  Widget _side(String role, String name) => _Panel(
    child: Column(
      children: [
        Text(role, style: const TextStyle(color: _muted, fontSize: 11)),
        Text(name, textAlign: TextAlign.center, style: _heading),
        const Text(
          'خسارة القوة —',
          style: TextStyle(fontSize: 11, color: Color(0xFFFF9C90)),
        ),
      ],
    ),
  );

  Widget _troopTable({
    required String Function(Object?) amount,
    Map<ArmyUnit, int>? totals,
  }) => ClipRRect(
    borderRadius: BorderRadius.circular(9),
    child: ColoredBox(
      color: _panel,
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.35)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: const TableBorder(
          horizontalInside: BorderSide(color: Color(0x29D4A648)),
        ),
        children: [
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFF21180E)),
            children: [
              for (final title in const [
                'الفئة', 'المجموع', 'الناجون', 'الجرحى', 'القتلى',
              ])
                _cell(title, color: _goldText),
            ],
          ),
          for (final entry in _groups.entries)
            TableRow(
              children: [
                _cell(entry.value, align: TextAlign.start),
                _cell(amount(totals?[entry.key])),
                _cell('—', color: const Color(0xFF8BE0A4)),
                _cell('—', color: const Color(0xFFFFD175)),
                _cell('—', color: const Color(0xFFFF8E80)),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _cell(String text, {Color? color, TextAlign align = TextAlign.center}) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
        child: Text(
          text,
          textAlign: align,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
        ),
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.color = _panel});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: const Color(0x66D4A648)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Padding(padding: const EdgeInsets.all(7), child: child),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 6),
    child: Semantics(header: true, child: Text(title, style: _heading)),
  );
}
