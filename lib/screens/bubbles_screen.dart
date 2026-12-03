// ignore_for_file: deprecated_member_use

import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/burgundy_theme.dart';

class BubblesScreen extends StatefulWidget {
  const BubblesScreen({super.key});

  @override
  State<BubblesScreen> createState() => _BubblesScreenState();
}

class _BubblesScreenState extends State<BubblesScreen> {
  static const _columns = 7;
  static const _rows = 7;
  static const _colors = [
    Color(0xFFD93643),
    Color(0xFFF3A934),
    Color(0xFF298D88),
    Color(0xFF8956BF),
  ];

  final _random = Random();
  late List<int?> _board;
  late int _next;
  int _score = 0;
  bool _lost = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _board = List.generate(
      _columns * _rows,
      (index) => index < _columns * 3 ? _random.nextInt(_colors.length) : null,
    );
    _next = _random.nextInt(_colors.length);
    _score = 0;
    _lost = false;
  }

  bool get _won => _board.every((cell) => cell == null);

  void _shoot(int column) {
    if (_lost || _won) return;
    var row = _rows - 1;
    while (row > 0 && _board[(row - 1) * _columns + column] == null) {
      row--;
    }
    final index = row * _columns + column;
    if (_board[index] != null) return;

    setState(() {
      _board[index] = _next;
      final group = <int>{index};
      final pending = [index];
      while (pending.isNotEmpty) {
        final cell = pending.removeLast();
        final neighbors = [
          if (cell >= _columns) cell - _columns,
          if (cell < _board.length - _columns) cell + _columns,
          if (cell % _columns > 0) cell - 1,
          if (cell % _columns < _columns - 1) cell + 1,
        ];
        for (final neighbor in neighbors) {
          if (_board[neighbor] == _next && group.add(neighbor)) {
            pending.add(neighbor);
          }
        }
      }
      if (group.length >= 3) {
        for (final cell in group) {
          _board[cell] = null;
        }
        _score += group.length * 10;
        for (var col = 0; col < _columns; col++) {
          var writeRow = 0;
          for (var readRow = 0; readRow < _rows; readRow++) {
            final readIndex = readRow * _columns + col;
            final bubble = _board[readIndex];
            if (bubble == null) continue;
            _board[readIndex] = null;
            _board[writeRow * _columns + col] = bubble;
            writeRow++;
          }
        }
      }
      _lost = _board.skip(_board.length - _columns).any((cell) => cell != null);
      final available = _board.whereType<int>().toSet().toList();
      if (available.isNotEmpty)
        _next = available[_random.nextInt(available.length)];
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Theme(
          data: BurgundyTheme.of(context),
          child: Scaffold(
            appBar: AppBar(title: const Text('فقاعات')),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    shrinkWrap: true,
                    children: [
                      Text(
                        'النقاط: $_score',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          textDirection: TextDirection.ltr,
                          children: List.generate(
                              _columns,
                              (column) => Expanded(
                                    child: Semantics(
                                      button: true,
                                      label: 'إطلاق نحو العمود ${column + 1}',
                                      child: InkWell(
                                        onTap: _won || _lost
                                            ? null
                                            : () => _shoot(column),
                                        child: Column(children: [
                                          for (var row = 0; row < _rows; row++)
                                            _bubble(_board[
                                                row * _columns + column]),
                                        ]),
                                      ),
                                    ),
                                  )),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _won
                            ? 'فزت!'
                            : _lost
                                ? 'وصلت الفقاعات إلى الأسفل.'
                                : 'اضغط على عمود لتجميع ٣ فقاعات من اللون نفسه.',
                        textAlign: TextAlign.center,
                      ),
                      if (!_won && !_lost)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Semantics(
                              label: 'الفقاعة التالية',
                              child: SizedBox(width: 47, child: _bubble(_next)),
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: () => setState(_reset),
                        child: const Text('إعادة اللعبة'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _bubble(int? index) => AspectRatio(
        aspectRatio: 1,
        child: index == null
            ? const SizedBox.shrink()
            : Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-.34, -.5),
                    colors: [
                      Colors.white70,
                      _colors[index],
                      _colors[index].withValues(alpha: .5)
                    ],
                    stops: const [0, .36, 1],
                  ),
                  border: Border.all(color: _colors[index]),
                ),
              ),
      );
}
