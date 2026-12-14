// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/jackaroo_online_service.dart';

class JackarooOnlineScreen extends StatefulWidget {
  const JackarooOnlineScreen({super.key, this.roomId, this.wild = false});

  final bool wild;

  final String? roomId;

  @override
  State<JackarooOnlineScreen> createState() => _JackarooOnlineScreenState();
}

class _JackarooOnlineScreenState extends State<JackarooOnlineScreen> {
  late final _service = JackarooOnlineService(widget.roomId, wild: widget.wild);
  int get _trackLength => widget.wild ? 52 : 76;
  late final _table = _service.watchTable();
  Timer? _clock;
  bool _busy = false;
  int? _card, _marble, _other, _split;
  ({Object? id, Object? revision})? _selection;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _act(String action, Map<String, Object?> data) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _service.act(action, data);
      if (mounted) {
        setState(() {
          _selection = null;
          _card = _marble = _other = _split = null;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : 'تعذر الاتصال. أعد المحاولة.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = Firebase.apps.isEmpty
        ? null
        : FirebaseAuth.instance.currentUser?.uid;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF1A1625),
        appBar: AppBar(
          title: Text(
            widget.wild
                ? 'جاكارو المجنونة · الأعاصير'
                : widget.roomId == null
                ? 'جاكارو أونلاين · الشائع'
                : 'جاكارو أونلاين',
          ),
        ),
        body: SafeArea(
          child: uid == null
              ? const Center(child: Text('سجّل الدخول للعب جاكارو.'))
              : StreamBuilder<JackarooData?>(
                  stream: _table,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text('تعذّر فتح طاولة جاكارو الآن.'),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final data = snapshot.data;
                    final status = data?['status'];
                    final now = DateTime.now().millisecondsSinceEpoch;
                    if (data == null ||
                        status == 'closed' ||
                        now - (data['updated'] as int) >
                            const Duration(minutes: 15).inMilliseconds) {
                      return _lobby(const [null, null, null, null], uid, null);
                    }
                    final players = List<String?>.from(data['players'] as List);
                    final seat = players.indexOf(uid);
                    if (status == 'lobby') return _lobby(players, uid, data);
                    return _MatchHand(
                      key: ValueKey((data['id'], uid, seat)),
                      service: _service,
                      uid: uid,
                      seated: seat >= 0 && status == 'playing',
                      builder: (hand) => _playing(data, hand, seat, now),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Map<String, Object?> _version(JackarooData data) => {
    'id': data['id'],
    'revision': data['revision'],
  };

  Widget _lobby(List<String?> players, String uid, JackarooData? data) {
    final names = data?['names'] as List?;
    return _layout([
      const Text(
        '٤ لاعبين · فريقان',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      const Text(
        'الأحمر والأصفر ضد الأزرق والأخضر',
        textAlign: TextAlign.center,
      ),
      if (widget.wild) ...[
        const SizedBox(height: 8),
        const Text(
          '🌪️ خانات الإعصار تمنح ٨ خطوات إضافية عند توفر حركة صالحة.',
          textAlign: TextAlign.center,
        ),
      ],
      const SizedBox(height: 16),
      for (var seat = 0; seat < 4; seat++)
        Card(
          child: ListTile(
            leading: Icon(Icons.circle, color: _seatColors[seat]),
            title: Text(names?[seat] as String? ?? 'المقعد ${seat + 1}'),
            trailing: players[seat] == uid
                ? TextButton(
                    onPressed: _busy || data == null
                        ? null
                        : () => _act('leave', _version(data)),
                    child: const Text('مغادرة'),
                  )
                : FilledButton(
                    onPressed:
                        _busy || players[seat] != null || players.contains(uid)
                        ? null
                        : () => _act('join', {'seat': seat}),
                    child: Text(players[seat] == null ? 'انضمام' : 'مشغول'),
                  ),
          ),
        ),
      if (_busy) const LinearProgressIndicator(),
    ]);
  }

  Widget _playing(JackarooData data, JackarooData? hand, int seat, int now) {
    final board = List<int>.from(data['marble'] as List);
    final names = List<String>.from(data['names'] as List);
    final turn = data['turn'] as int;
    final winner = data['winner'] as int?;
    final playing = data['status'] == 'playing';
    final seconds = math.max(
      0,
      ((data['deadline'] as int? ?? now) - now + 999) ~/ 1000,
    );
    final canPlay = playing && turn == seat && seconds > 0 && !_busy;
    final cards =
        seat >= 0 &&
            hand?['id'] == data['id'] &&
            hand?['version'] == (data['handVersions'] as List)[seat]
        ? (jsonDecode(hand!['cards'] as String) as List).cast<JackarooData>()
        : const <JackarooData>[];
    final version = (id: data['id'], revision: data['revision']);
    final card = version == _selection && _card != null && _card! < cards.length
        ? _card
        : null;
    final first = card == null ? null : _marble;
    final second = card == null ? null : _other;
    final rank = card == null ? null : cards[card]['rank'];
    final split = rank == '7' ? _split : null;
    final movesOwn =
        seat < 0 ||
            !board.skip(seat * 4).take(4).every((step) => step >= _trackLength)
        ? seat
        : (seat + 2) % 4;

    void selectMarble(int marble) {
      if (!canPlay || card == null) return;
      final targetSeat = marble ~/ 4;
      setState(() {
        if (targetSeat != movesOwn) {
          if (rank == 'J' && first != null && targetSeat % 2 != seat % 2) {
            _other = _other == marble ? null : marble;
          }
        } else if (split != null && first != null && first != marble) {
          _other = _other == marble ? null : marble;
        } else {
          _marble = first == marble ? null : marble;
          _other = null;
        }
      });
    }

    return _layout([
      Wrap(
        spacing: 6,
        runSpacing: 3,
        children: [
          for (var index = 0; index < 4; index++)
            Chip(
              avatar: Icon(Icons.circle, size: 14, color: _seatColors[index]),
              label: Text(
                names[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
      Text(
        winner != null
            ? (winner == 0
                  ? 'فاز فريق الأحمر والأصفر'
                  : 'فاز فريق الأزرق والأخضر')
            : 'دور ${names[turn]} · ${seconds}ث',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      Text(data['lastAction'] as String, textAlign: TextAlign.center),
      const SizedBox(height: 8),
      AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final size = bounds.maxWidth;
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _JackarooBoard(_trackLength)),
                for (final (id, progress) in board.indexed)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: _marblePoint(id, progress, size, _trackLength),
                      width: size * .047,
                      height: size * .047,
                    ),
                    child: Semantics(
                      label: 'حجر ${id % 4 + 1}، ${names[id ~/ 4]}',
                      button: canPlay,
                      selected: id == first || id == second,
                      child: GestureDetector(
                        onTap: canPlay ? () => selectMarble(id) : null,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _seatColors[id ~/ 4],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: id == first || id == second
                                  ? Colors.white
                                  : Colors.black87,
                              width: 2,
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
      if (seat < 0) const Text('وضع المشاهدة', textAlign: TextAlign.center),
      if (seat >= 0 && playing) ...[
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 5,
          children: [
            for (final (index, value) in cards.indexed)
              ChoiceChip(
                label: Text(
                  '${value['rank'] == 'TURBO'
                      ? '⚡ +٨'
                      : widget.wild && value['rank'] == '3'
                      ? '3 🌪️'
                      : value['rank']} ${value['suit']}',
                  textDirection: TextDirection.ltr,
                ),
                selected: card == index,
                onSelected: canPlay
                    ? (selected) => setState(() {
                        _selection = version;
                        _card = selected ? index : null;
                        _marble = _other = _split = null;
                      })
                    : null,
              ),
          ],
        ),
        if (rank == 'J') const Text('اختر حجرك ثم حجر الخصم لتبديلهما.'),
        if (widget.wild && rank == 'K')
          const Text(
            'الملك يحرّك الحجر ١٣ خطوة ويعيد أحجار الخصم غير المحمية في مساره إلى البيت.',
          ),
        if (widget.wild && rank == '3')
          const Text(
            'تحرّك ٣ خطوات، ثم خذ دفعة الإعصار إذا كان الهبوط متاحًا.',
          ),
        if (rank == '7')
          DropdownButtonFormField<int>(
            key: ValueKey((version, card)),
            initialValue: split ?? 0,
            decoration: const InputDecoration(labelText: 'حركة السبعة'),
            items: [
              const DropdownMenuItem(value: 0, child: Text('٧ لحجر واحد')),
              for (var value = 1; value < 7; value++)
                DropdownMenuItem(
                  value: value,
                  child: Text('$value ثم ${7 - value}'),
                ),
            ],
            onChanged: !canPlay
                ? null
                : (value) => setState(() {
                    _split = value == 0 ? null : value;
                    _other = null;
                  }),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            FilledButton(
              onPressed:
                  !canPlay ||
                      first == null ||
                      card == null ||
                      ((rank == 'J' || split != null) && second == null)
                  ? null
                  : () => _act('play', {
                      ..._version(data),
                      'card': card,
                      'marble': first,
                      'other': second,
                      'split': split,
                    }),
              child: const Text('لعب الورقة'),
            ),
            OutlinedButton(
              onPressed: !canPlay || card == null
                  ? null
                  : () => _act('burn', {..._version(data), 'card': card}),
              child: const Text('حرق الورقة'),
            ),
            if (seconds == 0)
              OutlinedButton(
                onPressed: _busy ? null : () => _act('timeout', _version(data)),
                child: const Text('تجاوز الدور المنتهي'),
              ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('إنهاء المباراة ومغادرة الطاولة؟'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('إلغاء'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('مغادرة'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true && mounted)
                        await _act('leave', _version(data));
                    },
              child: const Text('مغادرة'),
            ),
          ],
        ),
      ],
      if (!playing)
        FilledButton(
          onPressed: _busy
              ? null
              : () => _act('join', {'seat': seat < 0 ? 0 : seat}),
          child: const Text('مباراة جديدة'),
        ),
      if (_busy) const LinearProgressIndicator(),
    ]);
  }

  Widget _layout(List<Widget> children) => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );
}

class _MatchHand extends StatefulWidget {
  const _MatchHand({
    super.key,
    required this.service,
    required this.uid,
    required this.seated,
    required this.builder,
  });
  final JackarooOnlineService service;
  final String uid;
  final bool seated;
  final Widget Function(JackarooData?) builder;

  @override
  State<_MatchHand> createState() => _MatchHandState();
}

class _MatchHandState extends State<_MatchHand> {
  late final _stream = widget.service.watchHand(widget.uid);

  @override
  Widget build(BuildContext context) => !widget.seated
      ? widget.builder(null)
      : StreamBuilder<JackarooData?>(
          stream: _stream,
          builder: (context, snapshot) => Column(
            children: [
              if (snapshot.hasError)
                const Text('تعذّر عرض أوراقك. أعد فتح الطاولة.'),
              Expanded(child: widget.builder(snapshot.data)),
            ],
          ),
        );
}

const _seatColors = [
  Colors.redAccent,
  Colors.lightBlue,
  Colors.amber,
  Colors.greenAccent,
];

const _tornadoCells = {6, 19, 32, 45};

Offset _ring(double size, int cell, double radius, int length) {
  final angle = cell * 2 * math.pi / length;
  return Offset(
    size / 2 + math.cos(angle) * size * radius,
    size / 2 + math.sin(angle) * size * radius,
  );
}

Offset _marblePoint(int marble, int progress, double size, int length) {
  final seat = marble ~/ 4;
  if (progress < 0) {
    const bases = [
      Offset(.79, .79),
      Offset(.21, .79),
      Offset(.21, .21),
      Offset(.79, .21),
    ];
    final dx = marble % 2 == 0 ? -.027 : .027;
    final dy = marble % 4 < 2 ? -.027 : .027;
    return (bases[seat] + Offset(dx, dy)) * size;
  }
  final entry = seat * (length ~/ 4);
  return progress >= length
      ? _ring(size, entry, .34 - (progress - length) * .071, length)
      : _ring(size, (entry + progress) % length, .437, length);
}

class _JackarooBoard extends CustomPainter {
  _JackarooBoard(this.length);

  final int length;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final center = Offset(side / 2, side / 2);
    canvas.drawCircle(
      center,
      side * .49,
      Paint()..color = const Color(0xFF442835),
    );
    canvas.drawCircle(
      center,
      side * .48,
      Paint()..color = const Color(0xFF251C30),
    );
    final stride = length ~/ 4;
    for (var cell = 0; cell < length; cell++) {
      final spot = _ring(side, cell, .437, length);
      final tornado = length == 52 && _tornadoCells.contains(cell);
      canvas.drawCircle(
        spot,
        side * .014,
        Paint()
          ..color = tornado
              ? Colors.cyanAccent
              : cell % stride == 0
              ? _seatColors[cell ~/ stride]
              : Colors.white30,
      );
      if (tornado) {
        canvas.drawArc(
          Rect.fromCircle(center: spot, radius: side * .022),
          cell.toDouble(),
          math.pi * 1.55,
          false,
          Paint()
            ..color = Colors.cyanAccent.withValues(alpha: .85)
            ..strokeWidth = 1.5
            ..style = PaintingStyle.stroke,
        );
      }
    }
    for (var seat = 0; seat < 4; seat++) {
      final ink = Paint()..color = _seatColors[seat].withValues(alpha: .45);
      for (var marble = seat * 4; marble < seat * 4 + 4; marble++) {
        canvas.drawCircle(
          _marblePoint(marble, -1, side, length),
          side * .024,
          ink,
        );
        canvas.drawCircle(
          _marblePoint(marble, length + marble % 4, side, length),
          side * .024,
          ink,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _JackarooBoard oldDelegate) =>
      oldDelegate.length != length;
}
