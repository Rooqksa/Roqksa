// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../games/candy_battle.dart';
import '../widgets/candy_battle_board.dart';

class CandyBattleScreen extends StatefulWidget {
  const CandyBattleScreen({super.key});

  @override
  State<CandyBattleScreen> createState() => _CandyBattleScreenState();
}

class _CandyBattleScreenState extends State<CandyBattleScreen> {
  static const _names = ['أنت', 'سارة', 'خالد', 'نورة'];
  final _random = Random();
  Timer? _clock;
  late CandyBattle _battle;
  late DateTime _deadline;
  int _count = 4;
  int _remaining = CandyBattle.seconds;
  int _target = 1;
  bool _invalidMove = false;

  bool get _finished =>
      _remaining == 0 || _battle.finished || _battle.health.first == 0;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _clock?.cancel();
    _battle = CandyBattle('${_random.nextInt(1 << 30)}', _count);
    _target = 1;
    _invalidMove = false;
    _remaining = CandyBattle.seconds;
    _deadline = DateTime.now().add(
      const Duration(seconds: CandyBattle.seconds),
    );
    _clock = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        final ms = _deadline.difference(DateTime.now()).inMilliseconds;
        _remaining = ((ms + 999) ~/ 1000).clamp(0, CandyBattle.seconds);
        if (!_finished && timer.tick % 4 == 0) {
          final bots = [
            for (var i = 1; i < _count; i++)
              if (_battle.health[i] > 0) i,
          ];
          final actor = bots[_random.nextInt(bots.length)];
          final victims = [
            for (var i = 0; i < _count; i++)
              if (i != actor && _battle.health[i] > 0) i,
          ];
          _battle.hit(
            victims[_random.nextInt(victims.length)],
            60 * (1 + _random.nextInt(2)),
          );
          _target = _battle.opponent(0, _target) ?? _target;
        }
        if (_finished) timer.cancel();
      });
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final best = _battle.health.reduce(max);
    final status = _finished
        ? (_battle.health.first != best
              ? 'انتهت المعركة'
              : _battle.health.where((hp) => hp == best).length > 1
              ? 'تعادل'
              : 'فزت بالمعركة!')
        : _invalidMove
        ? 'بدّل قطعتين متجاورتين لتطابق ثلاث قطع'
        : 'اختر خصمًا وطابق الحلوى أو اضغط على القنبلة';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: candyBattleBackground,
        appBar: AppBar(
          title: const Text('كاندي'),
          backgroundColor: candyBattleBackground,
          foregroundColor: Colors.white,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      for (final count in [2, 4])
                        ChoiceChip(
                          label: Text(count == 2 ? 'لاعبان' : '٤ لاعبين'),
                          selected: _count == count,
                          onSelected: (_) {
                            if (_count == count) return;
                            setState(() {
                              _count = count;
                              _reset();
                            });
                          },
                        ),
                    ],
                  ),
                  const Text(
                    'تدريب ضد الكمبيوتر',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 8),
                  CandyBattleBoard(
                    key: ObjectKey(_battle),
                    battle: _battle,
                    names: _names.take(_count).toList(growable: false),
                    secondsLeft: _remaining,
                    status: status,
                    enabled: !_finished,
                    actor: 0,
                    active: _finished ? null : 0,
                    target: _battle.opponent(0, _target),
                    onTarget: (value) => setState(() => _target = value),
                    onMove: (from, to) {
                      if (_finished) return;
                      setState(() {
                        _invalidMove = !_battle.play(
                          actor: 0,
                          from: from,
                          to: to,
                          target: _target,
                        );
                        _target = _battle.opponent(0, _target) ?? _target;
                        if (_finished) _clock?.cancel();
                      });
                    },
                  ),
                  TextButton(
                    onPressed: () => setState(_reset),
                    child: const Text('إعادة المباراة'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
