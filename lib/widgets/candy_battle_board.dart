// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../games/candy_battle.dart';

const candyBattleBackground = Color(0xFF151027);
const _panel = Color(0xFF27193D);
const _gold = Color(0xFFFFE396);

class CandyBattleBoard extends StatefulWidget {
  const CandyBattleBoard({
    super.key,
    required this.battle,
    required this.names,
    required this.secondsLeft,
    required this.status,
    required this.enabled,
    required this.actor,
    required this.target,
    required this.onTarget,
    required this.onMove,
    this.active,
  });

  final CandyBattle battle;
  final List<String> names;
  final int secondsLeft;
  final int? actor;
  final int? target;
  final int? active;
  final String status;
  final bool enabled;
  final ValueChanged<int> onTarget;
  final void Function(int from, int to) onMove;

  @override
  State<CandyBattleBoard> createState() => _CandyBattleBoardState();
}

class _CandyBattleBoardState extends State<CandyBattleBoard> {
  static const _styles = [
    (Icons.favorite, Color(0xFFFF688C), Color(0xFFC82537), 'قلب'),
    (Icons.star, Color(0xFFFFDC5D), Color(0xFFF18418), 'نجمة'),
    (Icons.diamond, Color(0xFF65E9FF), Color(0xFF197BEA), 'ماسة'),
    (Icons.eco, Color(0xFF5DF39D), Color(0xFF168453), 'ورقة'),
    (Icons.bolt, Color(0xFFBB81FF), Color(0xFF602BC4), 'برق'),
    (Icons.local_fire_department, Color(0xFFFF709A), Color(0xFF8C4AC8), 'شعلة'),
  ];
  static const _fighterColors = [
    Colors.cyanAccent,
    Colors.pinkAccent,
    Colors.amberAccent,
    Colors.purpleAccent,
  ];

  int? _selected;
  Offset? _panStart;
  Offset? _panEnd;
  int _selectedAt = 0;

  void _move(int from, int to) {
    setState(() => _selected = null);
    widget.onMove(from, to);
  }

  void _tap(int index) {
    if (!widget.enabled) return;
    final selected = _selectedAt == widget.battle.index ? _selected : null;
    if (widget.battle.board[index] == CandyBattle.bomb) {
      _move(index, index);
    } else if (selected != null && CandyBattle.adjacent(selected, index)) {
      _move(selected, index);
    } else {
      setState(() {
        _selectedAt = widget.battle.index;
        _selected = selected == index ? null : index;
      });
    }
  }

  int? _indexAt(Offset value, double cellSize) {
    final row = (value.dy / cellSize).floor();
    final column = (value.dx / cellSize).floor();
    if (row < 0 ||
        column < 0 ||
        row >= CandyBattle.size ||
        column >= CandyBattle.size)
      return null;
    return row * CandyBattle.size + column;
  }

  void _release(double cellSize) {
    final start = _panStart;
    final end = _panEnd;
    _panStart = _panEnd = null;
    if (!widget.enabled || start == null || end == null) return;
    final from = _indexAt(start, cellSize);
    final delta = end - start;
    if (from == null || delta.distance < cellSize * .28) return;
    final to = delta.dx.abs() > delta.dy.abs()
        ? from + (delta.dx > 0 ? 1 : -1)
        : from + (delta.dy > 0 ? CandyBattle.size : -CandyBattle.size);
    if (to >= 0 && to < CandyBattle.cells && CandyBattle.adjacent(from, to))
      _move(from, to);
  }

  @override
  Widget build(BuildContext context) {
    final battle = widget.battle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            'معركة الحلوى  •  ${widget.secondsLeft} ث',
            style: const TextStyle(
              color: _gold,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 9),
        for (var i = 0; i < widget.names.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              children: [
                Expanded(child: _fighter(i)),
                if (i + 1 < widget.names.length) ...[
                  const SizedBox(width: 7),
                  Expanded(child: _fighter(i + 1)),
                ],
              ],
            ),
          ),
        const SizedBox(height: 5),
        Text(
          widget.status,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white),
        ),
        if (battle.combo > 1)
          Text(
            'سلسلة ×${battle.combo}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _gold, fontWeight: FontWeight.bold),
          ),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _panel,
              border: Border.all(color: const Color(0xFF6F4FA3)),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cellSize = constraints.maxWidth / CandyBattle.size;
                    return GestureDetector(
                      key: const ValueKey('candy-grid'),
                      behavior: HitTestBehavior.opaque,
                      onPanDown: widget.enabled
                          ? (details) => _panStart = details.localPosition
                          : null,
                      onPanUpdate: widget.enabled
                          ? (details) => _panEnd = details.localPosition
                          : null,
                      onPanEnd: widget.enabled
                          ? (_) => _release(cellSize)
                          : null,
                      onPanCancel: () => _panStart = _panEnd = null,
                      child: Column(
                        children: [
                          for (var r = 0; r < CandyBattle.size; r++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var c = 0; c < CandyBattle.size; c++)
                                    Expanded(
                                      child: _cell(
                                        r * CandyBattle.size + c,
                                        cellSize,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _cell(int index, double size) {
    final type = widget.battle.board[index];
    final (icon, light, dark, name) = type == CandyBattle.bomb
        ? (
            Icons.flare_rounded,
            const Color(0xFFFF9554),
            const Color(0xFFBC263A),
            'قنبلة',
          )
        : _styles[type];
    final selected = _selected == index && _selectedAt == widget.battle.index;
    return Semantics(
      label:
          '$name، صف ${index ~/ CandyBattle.size + 1}، عمود ${index % CandyBattle.size + 1}',
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: widget.enabled ? () => _tap(index) : null,
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .2),
            border: Border.all(
              color: selected ? _gold : Colors.white24,
              width: selected ? 2 : 1,
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [light, dark],
            ),
          ),
          child: Icon(
            icon,
            size: math.min(25.0, size * .58),
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _fighter(int index) {
    final color = _fighterColors[index];
    final hp = widget.battle.health[index];
    final hit = widget.battle.lastHit;
    final target = index == widget.target;
    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap:
            widget.actor != null &&
                widget.actor != index &&
                hp > 0 &&
                widget.enabled
            ? () => widget.onTarget(index)
            : null,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: target || widget.active == index ? color : Colors.white24,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.names[index],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  if (target) Icon(Icons.gps_fixed, color: color, size: 15),
                  if (hp == 0)
                    const Icon(Icons.close, color: Colors.redAccent, size: 15),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: hp / CandyBattle.maxHealth,
                  color: color,
                  backgroundColor: Colors.white12,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$hp / ${CandyBattle.maxHealth}',
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.end,
                      style: TextStyle(color: color, fontSize: 11),
                    ),
                  ),
                  if (hit != null && hit.target == index)
                    TweenAnimationBuilder<double>(
                      key: ValueKey(widget.battle.hitCount),
                      tween: Tween(begin: 1, end: 0),
                      duration: const Duration(milliseconds: 900),
                      builder: (context, opacity, child) =>
                          Opacity(opacity: opacity, child: child),
                      child: Text(
                        '−${hit.amount}',
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
