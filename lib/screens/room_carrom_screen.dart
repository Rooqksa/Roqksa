// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../games/room_carrom_game.dart';
import '../services/room_carrom_service.dart';

class RoomCarromScreen extends StatefulWidget {
  const RoomCarromScreen({super.key, required this.service});

  final RoomCarromService service;

  @override
  State<RoomCarromScreen> createState() => _RoomCarromScreenState();
}

class _RoomCarromScreenState extends State<RoomCarromScreen>
    with SingleTickerProviderStateMixin {
  static const _wine = Color(0xFF310713);
  static const _gold = Color(0xFFFFE0A3);
  static const _pink = Color(0xFFC64A74);
  late final _ticker = createTicker(_animate);
  late final Timer _clock;
  late final StreamSubscription<DocumentSnapshot<CarromData>> _table;
  final _profiles = <String, Future<CarromData?>>{};
  CarromData? _data;
  RoomCarromGame? _game;
  List<CarromShot> _shots = const [];
  Duration _frame = Duration.zero;
  DateTime? _lastSkip;
  double _carry = 0;
  int _strikerX = 160;
  Offset? _pull;
  bool _loading = true;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _table = widget.service.watch().listen(
      _sync,
      onError: (Object _) {
        if (mounted)
          setState(() {
            _failed = true;
            _loading = false;
          });
      },
    );
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    unawaited(_act(widget.service.open));
  }

  @override
  void dispose() {
    _clock.cancel();
    _ticker.dispose();
    unawaited(_table.cancel());
    super.dispose();
  }

  Future<void> _act(
    Future<void> Function() action, {
    bool silent = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذّر تسجيل الإجراء. تأكد أنك داخل الروم وحاول مرة ثانية.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _sync(DocumentSnapshot<CarromData> snapshot) {
    if (!mounted) return;
    final next = snapshot.data();
    final playable =
        next?['phase'] == 'playing' && RoomCarromService.available(next);
    setState(() {
      _loading = false;
      _failed = false;
      if (playable) {
        final data = next!;
        _shots = (data['shots'] as List)
            .map(
              (value) =>
                  CarromShot.fromMap(Map<String, dynamic>.from(value as Map)),
            )
            .toList(growable: false);
        if (_game == null || _data?['id'] != data['id']) {
          _stopAnimation();
          _game = RoomCarromGame(RoomCarromService.players(data).length);
          // A person entering mid-game sees the current board immediately.
          for (final shot in _shots) {
            _game!.replay(shot);
          }
        }
      } else {
        _stopAnimation();
        _game = null;
        _shots = const [];
      }
      _data = next;
    });
    _nextShot();
  }

  void _stopAnimation() {
    _ticker.stop();
    _pull = null;
    _strikerX = 160;
  }

  void _nextShot() {
    final game = _game;
    if (game == null ||
        game.moving ||
        game.finished ||
        game.nextShot >= _shots.length)
      return;
    setState(() {
      while (!game.finished && !game.moving && game.nextShot < _shots.length) {
        game.start(_shots[game.nextShot]);
      }
      _pull = null;
      _strikerX = 160;
    });
    if (game.moving) {
      _frame = Duration.zero;
      _carry = 0;
      _ticker.start();
    }
  }

  void _animate(Duration elapsed) {
    final game = _game!;
    _carry += math.min((elapsed - _frame).inMicroseconds / 1000000, .05);
    _frame = elapsed;
    while (game.moving && _carry >= RoomCarromGame.stepTime) {
      game.step();
      _carry -= RoomCarromGame.stepTime;
    }
    if (!game.moving) {
      _ticker.stop();
      _nextShot();
    }
    setState(() {});
  }

  int? get _remaining {
    final time = _data?['updatedAt'];
    if (time is! Timestamp) return null;
    final passed = DateTime.now().difference(time.toDate()).inMilliseconds;
    return (RoomCarromGame.turnSeconds - passed ~/ 1000).clamp(
      0,
      RoomCarromGame.turnSeconds,
    );
  }

  void _tick() {
    final game = _game;
    final data = _data;
    if (game == null || data == null || game.finished) return;
    setState(() {});
    final last = _lastSkip;
    final now = DateTime.now();
    if (_remaining != 0 ||
        game.moving ||
        _busy ||
        !RoomCarromService.available(data) ||
        !RoomCarromService.players(data).contains(widget.service.uid) ||
        (last != null && now.difference(last).inSeconds < 3))
      return;
    _lastSkip = now;
    unawaited(
      _act(
        () => widget.service.shoot(
          data['id'] as String,
          game.nextShot,
          const CarromShot(0, 0, 0),
        ),
        silent: true,
      ),
    );
  }

  Future<CarromData?> _profile(String uid) =>
      _profiles.putIfAbsent(uid, () async {
        return (await FirebaseFirestore.instance
                .collection('publicProfiles')
                .doc(uid)
                .get())
            .data();
      });

  Widget _player(
    String uid, {
    int? score,
    bool active = false,
    bool winner = false,
  }) => FutureBuilder<CarromData?>(
    future: _profile(uid),
    builder: (context, snapshot) {
      final data = snapshot.data;
      final photo = data?['photoUrl'];
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF711A3D) : const Color(0xFF4A1024),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? _gold : const Color(0xFF8F3452)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: _wine,
              foregroundColor: _gold,
              foregroundImage: photo is String && photo.isNotEmpty
                  ? NetworkImage(photo)
                  : null,
              child: const Icon(Icons.person, size: 15),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                data?['displayName'] as String? ?? 'لاعب',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _gold),
              ),
            ),
            if (winner) const Icon(Icons.emoji_events, color: _gold, size: 15),
            if (score != null)
              Text(' $score', style: const TextStyle(color: _gold)),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _wine,
        appBar: AppBar(
          title: const Text('كيرم'),
          centerTitle: true,
          foregroundColor: _gold,
          backgroundColor: _wine,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (_loading)
                    const Center(child: CircularProgressIndicator()),
                  if (_failed)
                    const Center(
                      child: Text(
                        'تعذّر تحميل طاولة الكيرم.',
                        style: TextStyle(color: _gold),
                      ),
                    ),
                  if (!_loading &&
                      !_failed &&
                      !RoomCarromService.available(data))
                    FilledButton(
                      onPressed: _busy ? null : () => _act(widget.service.open),
                      child: const Text('فتح طاولة كيرم'),
                    ),
                  if (!_failed &&
                      RoomCarromService.available(data) &&
                      data != null)
                    if (data['phase'] == 'lobby')
                      ..._lobby(data)
                    else if (_game case final game?)
                      ..._match(data, game),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _lobby(CarromData data) {
    final uid = widget.service.uid;
    final seated = RoomCarromService.players(data);
    final seats = data['seats'] as Map;
    final id = data['id'] as String;
    return [
      const _CarromBoardPreview(),
      const SizedBox(height: 12),
      Text(
        '${seated.length} / 4 لاعبين',
        textAlign: TextAlign.center,
        style: const TextStyle(color: _gold, fontSize: 18),
      ),
      const SizedBox(height: 10),
      for (final (index, slot) in RoomCarromService.slots.indexed) ...[
        if (seats[slot] == '')
          OutlinedButton.icon(
            onPressed: _busy || seated.contains(uid)
                ? null
                : () => _act(() => widget.service.seat(id, slot, join: true)),
            style: OutlinedButton.styleFrom(foregroundColor: _gold),
            icon: const Icon(Icons.add),
            label: Text('انضم للمقعد ${index + 1}'),
          )
        else ...[
          _player(seats[slot] as String, active: seats[slot] == uid),
          if (seats[slot] == uid)
            TextButton(
              onPressed: _busy
                  ? null
                  : () =>
                        _act(() => widget.service.seat(id, slot, join: false)),
              child: const Text('اترك المقعد'),
            ),
        ],
        const SizedBox(height: 5),
      ],
      if (seated.contains(uid))
        FilledButton(
          onPressed: _busy || seated.length < 2
              ? null
              : () => _act(() => widget.service.start(id)),
          child: const Text('ابدأ المباراة'),
        ),
      if (data['owner'] == uid)
        TextButton(
          onPressed: _busy ? null : () => _act(() => widget.service.close(id)),
          child: const Text('إغلاق الطاولة'),
        ),
    ];
  }

  List<Widget> _match(CarromData data, RoomCarromGame game) {
    final players = RoomCarromService.players(data);
    final uid = widget.service.uid;
    final remaining = _remaining;
    final finished = game.finished;
    final current = players[game.turn];
    final enabled =
        !_busy &&
        !game.moving &&
        !finished &&
        current == uid &&
        remaining != null &&
        remaining > 0 &&
        game.nextShot == _shots.length;
    final best = game.scores.reduce(math.max);
    return [
      for (var index = 0; index < players.length; index += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            children: [
              Expanded(
                child: _player(
                  players[index],
                  score: game.scores[index],
                  active: !finished && index == game.turn,
                  winner: finished && game.scores[index] == best,
                ),
              ),
              if (index + 1 < players.length) ...[
                const SizedBox(width: 7),
                Expanded(
                  child: _player(
                    players[index + 1],
                    score: game.scores[index + 1],
                    active: !finished && index + 1 == game.turn,
                    winner: finished && game.scores[index + 1] == best,
                  ),
                ),
              ],
            ],
          ),
        ),
      if (remaining != null && !finished)
        LinearProgressIndicator(
          value: remaining / RoomCarromGame.turnSeconds,
          color: _pink,
          backgroundColor: const Color(0xFF5A1431),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: FutureBuilder<CarromData?>(
          future: _profile(current),
          builder: (context, snapshot) => Text(
            finished
                ? (game.scores.where((score) => score == best).length > 1
                      ? 'انتهت بالتعادل'
                      : 'انتهت المباراة')
                : game.moving
                ? 'الضربة جارية'
                : current == uid
                ? 'دورك'
                : 'دور ${snapshot.data?['displayName'] ?? 'اللاعب التالي'}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _gold, fontSize: 17),
          ),
        ),
      ),
      AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final scale = RoomCarromGame.size / bounds.maxWidth;
            final striker = Offset(
              _strikerX.toDouble(),
              RoomCarromGame.baseline,
            );
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: !enabled
                  ? null
                  : (event) {
                      if ((event.localPosition * scale - striker).distance > 32)
                        return;
                      setState(() => _pull = Offset.zero);
                    },
              onPanUpdate: !enabled
                  ? null
                  : (event) {
                      if (_pull == null) return;
                      final pull = striker - event.localPosition * scale;
                      const limit = RoomCarromGame.maxPull;
                      setState(
                        () => _pull = Offset(
                          pull.dx.clamp(-limit, limit).toDouble(),
                          pull.dy.clamp(-limit, 0).toDouble(),
                        ),
                      );
                    },
              onPanCancel: () => setState(() => _pull = null),
              onPanEnd: !enabled
                  ? null
                  : (_) {
                      final pull = _pull;
                      setState(() => _pull = null);
                      if (pull == null || pull.dy > -5) return;
                      unawaited(
                        _act(
                          () => widget.service.shoot(
                            data['id'] as String,
                            game.nextShot,
                            CarromShot(
                              _strikerX,
                              pull.dx.round(),
                              pull.dy.round(),
                            ),
                          ),
                        ),
                      );
                    },
              child: CustomPaint(
                painter: _CarromBoard(
                  game: game,
                  strikerX: _strikerX,
                  aim: _pull,
                ),
                child: const SizedBox.expand(),
              ),
            );
          },
        ),
      ),
      if (!finished) ...[
        Slider(
          value: _strikerX.toDouble(),
          min: RoomCarromGame.minX.toDouble(),
          max: RoomCarromGame.maxX.toDouble(),
          activeColor: _pink,
          semanticFormatterCallback: (value) => 'موضع القرص ${value.round()}',
          onChanged: !enabled
              ? null
              : (value) => setState(() => _strikerX = value.round()),
        ),
        Text(
          enabled
              ? 'اضبط موضع القرص، ثم اسحبه للخلف وأفلت.'
              : 'انتظر دورك أو تابع المباراة.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _gold),
        ),
        if (_pull != null)
          LinearProgressIndicator(
            value: (_pull!.distance / RoomCarromGame.maxPull)
                .clamp(0, 1)
                .toDouble(),
            semanticsLabel: 'قوة الضربة',
            color: _pink,
          ),
      ],
      if (players.contains(uid))
        TextButton(
          onPressed: _busy
              ? null
              : () => _act(() => widget.service.close(data['id'] as String)),
          child: Text(finished ? 'إغلاق الطاولة' : 'إنهاء المباراة'),
        ),
    ];
  }
}

class _CarromBoardPreview extends StatelessWidget {
  const _CarromBoardPreview();

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 210,
      child: CustomPaint(painter: _CarromBoard(game: RoomCarromGame(2))),
    ),
  );
}

class _CarromBoard extends CustomPainter {
  const _CarromBoard({required this.game, this.strikerX = 160, this.aim});

  final RoomCarromGame game;
  final int strikerX;
  final Offset? aim;

  @override
  void paint(Canvas canvas, Size size) {
    const width = RoomCarromGame.size;
    canvas.save();
    canvas.scale(size.width / width, size.height / width);
    final board = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, width, width),
      const Radius.circular(16),
    );
    canvas.drawRRect(board, Paint()..color = const Color(0xFF861B41));
    final field = board.deflate(6);
    canvas.drawRRect(
      field,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFDFB0), Color(0xFFE8AB79), Color(0xFFF7C892)],
        ).createShader(field.outerRect),
    );
    final line = Paint()
      ..color = const Color(0xFFA65A48)
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;
    canvas.drawRect(const Rect.fromLTWH(48, 48, 224, 224), line);
    canvas.drawRect(const Rect.fromLTWH(53, 53, 214, 214), line);
    const center = Offset(width / 2, width / 2);
    canvas.drawCircle(center, 39, line);
    canvas.drawCircle(center, 44, line);
    for (final pocket in RoomCarromGame.pockets) {
      canvas.drawCircle(
        Offset(pocket.x, pocket.y),
        14,
        Paint()..color = const Color(0xFF38131B),
      );
    }
    for (final piece in game.pieces.where((piece) => !piece.pocketed)) {
      final point = piece.kind == CarromPieceKind.striker && !game.moving
          ? Offset(strikerX.toDouble(), RoomCarromGame.baseline)
          : Offset(piece.position.x, piece.position.y);
      final color = switch (piece.kind) {
        CarromPieceKind.ivory => const Color(0xFFFFE5AC),
        CarromPieceKind.charcoal => const Color(0xFF392829),
        CarromPieceKind.queen => const Color(0xFFA82A49),
        CarromPieceKind.striker => const Color(0xFFFFF0BE),
      };
      canvas.drawCircle(
        point + const Offset(0, 1.5),
        piece.kind.radius,
        Paint()..color = const Color(0x7A4B221F),
      );
      canvas.drawCircle(point, piece.kind.radius, Paint()..color = color);
      canvas.drawCircle(point, piece.kind.radius - 2, line);
      if (aim case final direction?
          when piece.kind == CarromPieceKind.striker) {
        if (direction.distance < 5) continue;
        canvas.save();
        canvas.clipRRect(field);
        final unit = direction / direction.distance;
        for (var distance = 17.0; distance <= 124; distance += 7) {
          canvas.drawCircle(
            point + unit * distance,
            1.6,
            Paint()..color = const Color(0xFF7F2A44),
          );
        }
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CarromBoard oldDelegate) => true;
}
