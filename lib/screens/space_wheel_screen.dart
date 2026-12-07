// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

class SpaceWheelScreen extends StatefulWidget {
  const SpaceWheelScreen({super.key});

  static const artwork = 'assets/games/space-wheel.webp';

  @override
  State<SpaceWheelScreen> createState() => _SpaceWheelScreenState();
}

class _SpaceWheelScreenState extends State<SpaceWheelScreen> {
  static const _gold = Color(0xFFFFD75D);
  static const _green = Color(0xFFB4FF59);
  static const _roundSeconds = 13;
  static const _tiers = [10, 500, 6000, 30000, 100000];
  static const _cabins = [
    (name: 'كتكوت', multiplier: 40, x: .539, y: .163),
    (name: 'فراولة', multiplier: 5, x: .775, y: .229),
    (name: 'بقرة', multiplier: 15, x: .864, y: .369),
    (name: 'جح', multiplier: 5, x: .771, y: .509),
    (name: 'سمك', multiplier: 25, x: .53, y: .564),
    (name: 'موز', multiplier: 5, x: .319, y: .509),
    (name: 'ربيان', multiplier: 10, x: .216, y: .367),
    (name: 'طماط', multiplier: 7, x: .31, y: .228),
  ];

  final _random = Random();
  Timer? _countdownTimer;
  Timer? _spinTimer;
  int _secondsRemaining = _roundSeconds;
  int _points = 100000;
  int _stake = 10;
  int? _selected;
  int? _highlight;
  bool _spinning = false;
  String _status = 'اختر كابينتك';

  @override
  void initState() {
    super.initState();
    _beginCountdown();
  }

  void _beginCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = _roundSeconds - timer.tick;
      if (remaining <= 0) {
        timer.cancel();
        _spin();
      } else {
        setState(() => _secondsRemaining = remaining);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _spinTimer?.cancel();
    super.dispose();
  }

  void _select(int index) {
    setState(() {
      _selected = index;
      _highlight = null;
      _status = _cabins[index].name;
    });
  }

  void _spin() {
    final stake = _selected != null && _stake <= _points ? _stake : 0;
    final winner = _random.nextInt(_cabins.length);
    final prize = _selected == winner ? stake * _cabins[winner].multiplier : 0;
    setState(() {
      _points -= stake;
      _selected = null;
      _spinning = true;
      _highlight = 0;
      _status = 'العجلة تدور…';
    });
    _spinTimer = Timer.periodic(const Duration(milliseconds: 85), (timer) {
      if (timer.tick < 16) {
        setState(() => _highlight = timer.tick % _cabins.length);
        return;
      }
      timer.cancel();
      setState(() {
        _highlight = winner;
        _points += prize;
        _spinning = false;
        _secondsRemaining = _roundSeconds;
        _status = prize > 0
            ? '${_cabins[winner].name}\n+$prize نقطة'
            : _cabins[winner].name;
      });
      _beginCountdown();
    });
  }

  Widget _cabinButton(int index, {bool showHighlight = true}) {
    final cabin = _cabins[index];
    final selected = _selected == index;
    final highlighted = _highlight == index;
    final border = highlighted ? _gold : _green;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: showHighlight && (highlighted || selected)
          ? BorderSide(color: border, width: 2)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      label: '${cabin.name}، ${cabin.multiplier} أضعاف',
      selected: selected,
      child: Material(
        color: Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _spinning ? null : () => _select(index),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  Widget _coinButton(int value) {
    final enabled = !_spinning && value <= _points;
    final selected = value == _stake;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Semantics(
          selected: selected,
          child: FilledButton(
            onPressed: enabled ? () => setState(() => _stake = value) : null,
            style: FilledButton.styleFrom(
              backgroundColor: _gold,
              foregroundColor: const Color(0xFF301044),
              disabledBackgroundColor: const Color(0xFF533B68),
              disabledForegroundColor: Colors.white70,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              minimumSize: const Size(0, 42),
              side: BorderSide(
                color: selected ? _green : Colors.transparent,
                width: 2,
              ),
            ),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text('$value')),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF100820),
        appBar: AppBar(
          title: const Text('عجلة روقكسا'),
          backgroundColor: const Color(0xFF210E3C),
          foregroundColor: Colors.white,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        'نقاط اللعب المجانية: $_points',
                        style: const TextStyle(
                          color: _gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    AspectRatio(
                      aspectRatio: 1086 / 1280,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final height = constraints.maxHeight;
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.topCenter,
                                  maxHeight: width * 1448 / 1086,
                                  minHeight: width * 1448 / 1086,
                                  child: Image.asset(
                                    SpaceWheelScreen.artwork,
                                    fit: BoxFit.fill,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                              ),
                              for (var index = 0; index < _cabins.length; index++)
                                Positioned(
                                  left: width * (_cabins[index].x - .087),
                                  top: height *
                                      (_cabins[index].y * 1448 / 1280 - .067),
                                  width: width * .174,
                                  height: height * .134,
                                  child: _cabinButton(index),
                                ),
                              Positioned(
                                left: width * .429,
                                top: height * .326,
                                width: width * .216,
                                height: width * .216,
                                child: DecoratedBox(
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0xFF2C0A4D),
                                  ),
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Text(
                                        _status,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: _gold,
                                          fontSize: width * .035,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              for (final (index, x) in [
                                (0, .198),
                                (1, .326),
                                (2, .455),
                              ])
                                Positioned(
                                  left: width * x,
                                  top: height * .888,
                                  width: width * .12,
                                  height: height * .085,
                                  child: _cabinButton(index),
                                ),
                              Positioned(
                                left: width * .594,
                                top: height * .885,
                                width: width * .32,
                                height: height * .085,
                                child: DecoratedBox(
                                  decoration: const BoxDecoration(
                                    color: _gold,
                                    borderRadius: BorderRadius.all(
                                      Radius.circular(28),
                                    ),
                                  ),
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _spinning
                                            ? 'العجلة تدور'
                                            : 'تبدأ خلال $_secondsRemaining ث',
                                        style: const TextStyle(
                                          color: Color(0xFF301044),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF291045),
                        border: Border.all(color: const Color(0xFFE73EFF)),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(children: _tiers.map(_coinButton).toList()),
                    ),
                    if (_points < _tiers.first && !_spinning)
                      TextButton(
                        onPressed: () => setState(() {
                          _points = 100000;
                          _stake = _tiers.first;
                        }),
                        child: const Text('تجديد نقاط اللعب المجانية'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
