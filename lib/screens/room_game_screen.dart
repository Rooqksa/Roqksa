// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../widgets/game_themes.dart';

import '../games/candy_battle.dart';
import '../games/room_carrom_game.dart';
import '../games/room_eight_ball.dart';
import '../games/room_game_round.dart';
import '../services/room_game_service.dart';
import '../widgets/candy_battle_board.dart';
import '../widgets/carrom_striker_control.dart';
import '../widgets/royal_carrom_design.dart';
import '../widgets/room_eight_ball_board.dart';

class RoomGameScreen extends StatefulWidget {
  const RoomGameScreen({
    super.key,
    required this.service,
    this.watchOnly = false,
  });

  final RoomGameService service;
  final bool watchOnly;

  @override
  State<RoomGameScreen> createState() => _RoomGameScreenState();
}

class _RoomGameScreenState extends State<RoomGameScreen>
    with SingleTickerProviderStateMixin {
  static const _wine = Color(0xFF310713);
  static const _gold = Color(0xFFFFE0A3);
  static const _pink = Color(0xFFC64A74);
  late final _ticker = createTicker(_animate);
  final _boardRepaint = ValueNotifier<int>(0);
  late final Timer _clock;
  late final StreamSubscription<DocumentSnapshot<RoomGameData>> _table;
  final _profiles = <String, Future<RoomGameData?>>{};
  RoomGameData? _data;
  RoomCarromGame? _game;
  RoomEightBall? _pool;
  List<Map> _poolShots = const [];
  Offset _poolAim = const Offset(1, 0);
  double _poolPower = .75;
  RoomGameRound? _round;
  CandyBattle? _candyBattle;
  Future<List<String>>? _candyNames;
  int? _candyTarget;
  Stream<QuerySnapshot<RoomGameData>>? _viewers;
  DateTime? _viewedAt;
  late bool _spectating = widget.watchOnly;
  RoomGame get _kind => widget.service.game;
  List<CarromShot> _shots = const [];
  Duration _frame = Duration.zero;
  DateTime? _lastSkip;
  double _carry = 0;
  int _strikerX = 160;
  Offset? _pull;
  Offset? _carromAim;
  double _carromPower = 55;
  bool _loading = true;
  bool _busy = false;
  bool _failed = false;
  bool _replayingCarrom = false;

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
    if (!widget.watchOnly) unawaited(_act(widget.service.open));
  }

  @override
  void dispose() {
    _clock.cancel();
    _ticker.dispose();
    _boardRepaint.dispose();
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

  void _sync(DocumentSnapshot<RoomGameData> snapshot) {
    if (!mounted) return;
    final next = snapshot.data();
    final playable =
        next?['phase'] == 'playing' && RoomGameService.available(next);
    RoomCarromGame? boardToRestore;
    setState(() {
      _loading = false;
      _failed = false;
      if (_data?['id'] != next?['id']) {
        _viewedAt = null;
        final id = next?['id'];
        _viewers = id == null
            ? null
            : widget.service.viewers
                  .where('matchId', isEqualTo: id)
                  .snapshots();
      }
      final candy = playable && RoomGameService.isCandyBattle(next);
      if (candy) {
        final players = RoomGameService.players(next!);
        if (_candyBattle == null || _data?['id'] != next['id']) {
          _candyTarget = null;
          _candyNames = Future.wait([
            for (final player in players)
              _profile(player)
                  .then(
                    (profile) => profile?['displayName'] as String? ?? 'لاعب',
                  )
                  .catchError((Object _) => 'لاعب'),
          ]);
        }
        final battle = CandyBattle(next['id'] as String, players.length);
        for (final move in next['shots'] as List) {
          battle.replay(move as Map);
        }
        _candyBattle = battle;
      } else {
        _candyBattle = null;
        _candyNames = null;
      }
      final pool = playable && _kind == RoomGame.eightBall;
      if (pool) {
        _poolShots = (next!['shots'] as List).cast<Map>();
        if (_pool == null || _data?['id'] != next['id']) {
          _ticker.stop();
          final game = RoomEightBall();
          for (final action in _poolShots) {
            game.replay(action);
          }
          _pool = game;
          _poolAim = const Offset(1, 0);
        }
      } else {
        _pool = null;
        _poolShots = const [];
      }
      _round = playable && _kind != RoomGame.carrom && !candy && !pool
          ? RoomGameRound(
              _kind,
              next!['id'] as String,
              RoomGameService.players(next).length,
              next['shots'] as List,
            )
          : null;
      if (playable && _kind == RoomGame.carrom) {
        final data = next!;
        _shots = (data['shots'] as List)
            .map(
              (value) =>
                  CarromShot.fromMap(Map<String, dynamic>.from(value as Map)),
            )
            .toList(growable: false);
        if (_game == null || _data?['id'] != data['id']) {
          _stopAnimation();
          _game = RoomCarromGame(
            RoomGameService.players(data).length,
            seatSides: data['physics'] == RoomCarromGame.seatSidesVersion,
          );
          if (_shots.isNotEmpty) {
            _replayingCarrom = true;
            boardToRestore = _game;
          }
        }
      } else {
        if (_kind != RoomGame.eightBall || !pool) _stopAnimation();
        _game = null;
        _shots = const [];
      }
      _data = next;
    });
    if (boardToRestore case final game?) {
      unawaited(_restoreBoard(game, _shots));
    } else {
      _nextShot();
    }
    _nextPoolShot();
    _registerView();
  }

  Future<void> _restoreBoard(
    RoomCarromGame game,
    List<CarromShot> history,
  ) async {
    for (var index = 0; index < history.length && !game.finished; index++) {
      if (index.isEven) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
        if (!mounted || _game != game) return;
      }
      game.replay(history[index]);
    }
    setState(() => _replayingCarrom = false);
    _nextShot();
  }

  void _stopAnimation() {
    _ticker.stop();
    _replayingCarrom = false;
    _pull = null;
    _carromAim = null;
    _carromPower = 55;
    _strikerX = 160;
  }

  void _nextShot() {
    final game = _game;
    if (game == null ||
        _replayingCarrom ||
        game.moving ||
        game.finished ||
        game.nextShot >= _shots.length)
      return;
    setState(() {
      while (!game.finished && !game.moving && game.nextShot < _shots.length) {
        game.start(_shots[game.nextShot]);
      }
      _pull = null;
      _carromAim = null;
      _strikerX = 160;
    });
    if (game.moving) {
      _frame = Duration.zero;
      _carry = 0;
      _ticker.start();
    }
  }

  void _nextPoolShot() {
    final pool = _pool;
    if (pool == null || pool.moving || pool.finished) return;
    while (!pool.finished && !pool.moving && pool.index < _poolShots.length) {
      pool.start(_poolShots[pool.index]);
    }
    if (pool.moving) {
      _frame = Duration.zero;
      _carry = 0;
      _ticker.start();
    }
  }

  void _animate(Duration elapsed) {
    if (_pool case final pool?) {
      _carry += math.min((elapsed - _frame).inMicroseconds / 1000000, .05);
      _frame = elapsed;
      while (pool.moving && _carry >= RoomEightBall.stepTime) {
        pool.step();
        _carry -= RoomEightBall.stepTime;
      }
      if (!pool.moving) {
        _ticker.stop();
        _nextPoolShot();
        setState(() {});
      }
      _boardRepaint.value++;
      return;
    }
    final game = _game!;
    _carry += math.min((elapsed - _frame).inMicroseconds / 1000000, .05);
    _frame = elapsed;
    while (game.moving && _carry >= RoomCarromGame.stepTime) {
      game.step();
      _carry -= RoomCarromGame.stepTime;
    }
    if (!game.moving) {
      _ticker.stop();
      setState(() {});
      _nextShot();
    } else {
      _boardRepaint.value++;
    }
  }

  int? get _remaining {
    final time = _data?['updatedAt'];
    if (time is! Timestamp) return null;
    final passed = DateTime.now().difference(time.toDate()).inMilliseconds;
    final limit = RoomGameService.isCandyBattle(_data)
        ? CandyBattle.turnSeconds
        : RoomCarromGame.turnSeconds;
    return (limit - passed ~/ 1000).clamp(0, limit);
  }

  int? get _candySeconds {
    final start = _data?['battleStartedAt'];
    if (start is! Timestamp) return null;
    final elapsed = DateTime.now().difference(start.toDate()).inMilliseconds;
    return (CandyBattle.seconds - elapsed ~/ 1000).clamp(
      0,
      CandyBattle.seconds,
    );
  }

  void _registerView() {
    final data = _data;
    if (data == null ||
        !RoomGameService.available(data) ||
        RoomGameService.players(data).contains(widget.service.uid))
      return;
    final now = DateTime.now();
    final lastView = _viewedAt;
    if (lastView != null && now.difference(lastView).inSeconds < 25) return;
    _viewedAt = now;
    unawaited(
      widget.service
          .markViewing(data['id'] as String)
          .catchError((Object error) {}),
    );
  }

  void _tick() {
    _registerView();
    if (_data != null) setState(() {});
    final candy = _candyBattle;
    final activeTable = _data;
    if (candy != null && activeTable != null) {
      final last = _lastSkip;
      final now = DateTime.now();
      if (!candy.finished &&
          (_candySeconds ?? 0) > 0 &&
          _remaining == 0 &&
          RoomGameService.available(activeTable) &&
          RoomGameService.players(activeTable).contains(widget.service.uid) &&
          !_busy &&
          (last == null || now.difference(last).inSeconds >= 3)) {
        _lastSkip = now;
        unawaited(
          _act(
            () => widget.service.play(
              activeTable['id'] as String,
              candy.index,
              const {'pass': 1},
              pass: true,
            ),
            silent: true,
          ),
        );
      }
      return;
    }
    final round = _round;
    final table = _data;
    final pool = _pool;
    if (pool != null &&
        table != null &&
        !pool.finished &&
        !pool.moving &&
        _remaining == 0 &&
        RoomGameService.available(table) &&
        RoomGameService.players(table).contains(widget.service.uid) &&
        !_busy &&
        (_lastSkip == null ||
            DateTime.now().difference(_lastSkip!).inSeconds >= 3)) {
      _lastSkip = DateTime.now();
      unawaited(
        _act(
          () => widget.service.play(table['id'] as String, pool.index, const {
            'pass': 1,
          }, pass: true),
          silent: true,
        ),
      );
    }
    if (round != null &&
        table != null &&
        !round.finished &&
        _remaining == 0 &&
        RoomGameService.players(table).contains(widget.service.uid) &&
        (_lastSkip == null ||
            DateTime.now().difference(_lastSkip!).inSeconds >= 3)) {
      _lastSkip = DateTime.now();
      unawaited(
        _act(
          () => widget.service.play(table['id'] as String, round.index, const {
            'pass': 1,
          }, pass: true),
          silent: true,
        ),
      );
    }
    final game = _game;
    final data = _data;
    if (game == null || data == null || game.finished) return;
    final last = _lastSkip;
    final now = DateTime.now();
    if (_remaining != 0 ||
        _replayingCarrom ||
        game.moving ||
        _busy ||
        !RoomGameService.available(data) ||
        !RoomGameService.players(data).contains(widget.service.uid) ||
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

  Future<RoomGameData?> _profile(String uid) =>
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
  }) => FutureBuilder<RoomGameData?>(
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
    final royal = _kind == RoomGame.carrom;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: royal ? const Color(0xFF192023) : _wine,
        appBar: AppBar(
          actions: [
            if(royal) const ThemeTools('carrom'),
            if(_kind==RoomGame.ludo) const ThemeTools('ludo'),
          ],
          title: royal ? null : Text(_kind.title),
          toolbarHeight: royal ? 42 : null,
          centerTitle: true,
          foregroundColor: royal ? royalCarromGold : _gold,
          backgroundColor: royal ? const Color(0xFF192023) : _wine,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (royal) const RoyalCarromTitle(),
                  if (_loading)
                    const Center(child: CircularProgressIndicator()),
                  if (_failed)
                    const Center(
                      child: Text(
                        'تعذّر تحميل الطاولة.',
                        style: TextStyle(color: _gold),
                      ),
                    ),
                  if (!_loading && !_failed && !RoomGameService.available(data))
                    if (widget.watchOnly)
                      const Center(
                        child: Text(
                          'لا توجد طاولة مفتوحة الآن.',
                          style: TextStyle(color: _gold),
                        ),
                      )
                    else
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _act(widget.service.open),
                        child: const Text('فتح طاولة'),
                      ),
                  if (!_failed &&
                      RoomGameService.available(data) &&
                      data != null) ...[
                    _watchHeader(data),
                    if (data['phase'] == 'lobby')
                      ..._lobby(data)
                    else if (_game case final game?)
                      ..._match(data, game)
                    else if (_pool case final pool?)
                      ..._matchPool(data, pool)
                    else if (_candyBattle case final battle?)
                      ..._matchCandy(data, battle)
                    else if (_round case final round?)
                      ..._matchOther(data, round),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _watchHeader(RoomGameData data) {
    final players = RoomGameService.players(data);
    return StreamBuilder<QuerySnapshot<RoomGameData>>(
      stream: _viewers,
      builder: (context, snapshot) {
        final now = DateTime.now();
        final count = snapshot.data?.docs.where((doc) {
          final seen = doc.data()['seenAt'];
          return !players.contains(doc.id) &&
              seen is Timestamp &&
              now.difference(seen.toDate()).inSeconds < 65;
        }).length;
        return Row(
          children: [
            if (count != null)
              Chip(
                avatar: const Icon(Icons.visibility_outlined, size: 18),
                label: Text('$count مشاهدة'),
              ),
            if (data['phase'] == 'playing' &&
                !players.contains(widget.service.uid))
              const Expanded(
                child: Text(
                  'أنت تشاهد المباراة',
                  textAlign: TextAlign.end,
                  style: TextStyle(color: _gold),
                ),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _lobby(RoomGameData data) {
    final uid = widget.service.uid;
    final seated = RoomGameService.players(data);
    final joined = seated.contains(uid);
    final seats = data['seats'] as Map;
    final id = data['id'] as String;
    final target = RoomGameService.target(data);
    final pool = _kind == RoomGame.eightBall;
    final slots = pool ? RoomGameService.slots.take(2) : RoomGameService.slots;
    final free = slots.where((slot) => seats[slot] == '');
    void join(String slot) {
      setState(() => _spectating = false);
      unawaited(_act(() => widget.service.seat(id, slot)));
    }

    final royal = _kind == RoomGame.carrom;
    final owner = data['owner'] == uid;
    bool canSelect(int count) => !_busy && count >= seated.length;
    void choose(int count) =>
        unawaited(_act(() => widget.service.setTarget(id, count)));
    final status = Text(
      _spectating && !joined
          ? 'أنت تشاهد · ${seated.length} / $target'
          : '${seated.length} / $target لاعبين',
      textAlign: TextAlign.center,
      style: const TextStyle(color: _gold, fontSize: 18),
    );
    final seatTiles = [
      for (final (index, slot) in slots.indexed)
        if (royal)
          _royalPlayer(
            index,
            seats[slot] as String,
            onTap: seats[slot] == '' && !_busy ? () => join(slot) : null,
          )
        else
          _seat(
            index,
            seats[slot] as String,
            seats[slot] == '' && !_busy ? () => join(slot) : null,
          ),
    ];

    return [
      if (royal) ...[
        RoyalCarromModes(
          selected: target,
          canSelect: canSelect,
          onSelect: owner ? choose : null,
        ),
        _playerRow(seatTiles.take(2)),
        const SizedBox(height: 9),
        const AspectRatio(aspectRatio: 1, child: _CarromBoardPreview()),
        const SizedBox(height: 9),
        _playerRow(seatTiles.skip(2)),
        if (owner && target != 3)
          TextButton(
            onPressed: canSelect(3) ? () => choose(3) : null,
            child: const Text('٣ لاعبين'),
          ),
      ] else ...[
        const Icon(Icons.sports_esports_rounded, size: 112, color: _gold),
      ],
      const SizedBox(height: 16),
      status,
      const Text(
        'تبدأ المباراة تلقائيًا عند اكتمال العدد',
        textAlign: TextAlign.center,
        style: TextStyle(color: _gold),
      ),
      if (!royal) ...[
        if (owner && !pool)
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              const Text('عدد اللاعبين', style: TextStyle(color: _gold)),
              for (final count in [
                2,
                if (!RoomGameService.isCandyBattle(data)) 3,
                4,
              ])
                ChoiceChip(
                  label: Text(['٢', '٣', '٤'][count - 2]),
                  selected: count == target,
                  onSelected: canSelect(count) ? (_) => choose(count) : null,
                ),
            ],
          ),
        const SizedBox(height: 14),
        _playerRow(seatTiles),
      ],
      const SizedBox(height: 16),
      if (!joined && free.isNotEmpty)
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _gold,
            foregroundColor: _wine,
          ),
          onPressed: _busy ? null : () => join(free.first),
          child: const Text('انضم'),
        ),
      TextButton.icon(
        onPressed: _busy || (_spectating && !joined)
            ? null
            : () {
                setState(() => _spectating = true);
                if (joined) unawaited(_act(() => widget.service.leaveSeat(id)));
              },
        icon: const Icon(Icons.visibility_outlined),
        label: Text(joined ? 'اترك المقعد وشاهد' : 'مشاهدة'),
      ),
      if (data['owner'] == uid)
        TextButton(
          onPressed: _busy ? null : () => _act(() => widget.service.close(id)),
          child: const Text('إغلاق الطاولة'),
        ),
    ];
  }

  Widget _seat(int index, String uid, VoidCallback? onTap) {
    return FutureBuilder<RoomGameData?>(
      future: uid.isEmpty ? null : _profile(uid),
      builder: (context, snapshot) {
        final name = snapshot.data?['displayName'] as String?;
        final photo = snapshot.data?['photoUrl'] as String?;
        final own = uid == widget.service.uid;
        return Column(
          children: [
            Tooltip(
              message: 'المقعد ${index + 1}',
              child: InkResponse(
                onTap: onTap,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: own ? _gold : _pink),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xFF4A1024),
                      foregroundColor: _gold,
                      foregroundImage: photo != null && photo.isNotEmpty
                          ? NetworkImage(photo)
                          : null,
                      child: Icon(
                        uid.isEmpty ? Icons.chair_rounded : Icons.person,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              own ? 'مقعدك' : name ?? (uid.isEmpty ? 'فارغ' : 'لاعب'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _gold),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _matchCandy(RoomGameData data, CandyBattle battle) {
    final players = RoomGameService.players(data);
    final uid = widget.service.uid;
    final seat = uid == null ? -1 : players.indexOf(uid);
    final seconds = _candySeconds;
    final finished = battle.finished || seconds == 0;
    final canMove =
        seat >= 0 &&
        seat == battle.turn &&
        battle.health[seat] > 0 &&
        !_busy &&
        !finished &&
        (seconds ?? 0) > 0 &&
        (_remaining ?? 0) > 0;
    final target = seat >= 0 ? battle.opponent(seat, _candyTarget) : null;
    final best = battle.health.reduce(math.max);

    return [
      FutureBuilder<List<String>>(
        future: _candyNames,
        builder: (context, snapshot) {
          final names = [
            for (var i = 0; i < players.length; i++)
              i == seat ? 'أنت' : snapshot.data?[i] ?? 'لاعب ${i + 1}',
          ];
          final winners = [
            for (var i = 0; i < players.length; i++)
              if (battle.health[i] == best) names[i],
          ];
          final status = finished
              ? (winners.length > 1
                    ? 'انتهت بالتعادل'
                    : 'الفائز: ${winners.single}')
              : seconds == null
              ? 'جارٍ بدء المباراة…'
              : canMove
              ? 'دورك · ${_remaining ?? 0} ث · اختر هدفك وطابق الحلوى'
              : 'دور ${names[battle.turn]} · ${_remaining ?? 0} ث';
          return CandyBattleBoard(
            key: ValueKey(data['id']),
            battle: battle,
            names: names,
            secondsLeft: seconds ?? CandyBattle.seconds,
            status: status,
            enabled: canMove,
            actor: seat >= 0 ? seat : null,
            target: target,
            active: finished ? null : battle.turn,
            onTarget: (value) => setState(() => _candyTarget = value),
            onMove: (from, to) {
              if (!canMove || target == null) return;
              if (!battle.validMove(from, to)) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text('بدّل قطعتين لتطابق ثلاث حلوى.'),
                    ),
                  );
                return;
              }
              unawaited(
                _act(
                  () => widget.service.play(
                    data['id'] as String,
                    battle.index,
                    {'from': from, 'to': to, 'target': target},
                  ),
                ),
              );
            },
          );
        },
      ),
      if (seat >= 0)
        TextButton(
          onPressed: _busy
              ? null
              : () => _act(() => widget.service.close(data['id'] as String)),
          child: Text(finished ? 'إغلاق الطاولة' : 'إنهاء المباراة'),
        ),
    ];
  }

  List<Widget> _matchOther(RoomGameData data, RoomGameRound round) {
    final players = RoomGameService.players(data);
    final active = players[round.turn] == widget.service.uid;
    final enabled =
        active && !_busy && (_remaining ?? 0) > 0 && !round.finished;
    final best = round.scores.reduce(math.max);
    void send(Map<String, int> value) => unawaited(
      _act(() => widget.service.play(data['id'] as String, round.index, value)),
    );
    const symbols = ['🍒', '🍋', '🍇', '🍊', '🍓', '🥝'];
    const bubbles = ['🔴', '🟡', '🟣', '🟠', '🔵', '🟢'];
    final choices = _kind == RoomGame.bubbles ? bubbles : symbols;
    return [
      for (final (index, player) in players.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: _player(
            player,
            score: round.scores[index],
            active: !round.finished && index == round.turn,
            winner: round.finished && round.scores[index] == best,
          ),
        ),
      if (round.finished)
        Text(
          round.scores.where((score) => score == best).length > 1
              ? 'انتهت بالتعادل'
              : 'انتهت المباراة',
          style: const TextStyle(color: _gold),
        )
      else ...[
        FutureBuilder<RoomGameData?>(
          future: _profile(players[round.turn]),
          builder: (context, snapshot) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '${active ? 'دورك' : 'دور ${snapshot.data?['displayName'] ?? 'اللاعب التالي'}'} · ${_remaining ?? 0} ث',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _gold),
            ),
          ),
        ),
        if (_kind.race) ...[
          if (_kind==RoomGame.ludo)
            ThemedBoard('ludo',child:Padding(padding:const EdgeInsets.all(18),
              child:Column(children:[
                for(final score in round.scores)
                  Padding(padding:const EdgeInsets.symmetric(vertical:12),child:LinearProgressIndicator(
                    value:(score/round.goal).clamp(0.0,1.0),color:_pink,minHeight:10)),
              ])))
          else for (final score in round.scores)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: LinearProgressIndicator(
                value: (score / round.goal).clamp(0.0, 1.0),
                color: _pink,
              ),
            ),
          if (round.lastRoll > 0)
            Text(
              'آخر رمية ${round.lastRoll}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _gold),
            ),
          FilledButton(
            onPressed: enabled ? () => send(const {'play': 1}) : null,
            child: const Text('ارمِ النرد'),
          ),
        ] else if (_kind == RoomGame.quiz) ...[
          Text(
            round.question.$1,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _gold, fontSize: 20),
          ),
          for (final (index, answer) in round.question.$2.indexed)
            OutlinedButton(
              onPressed: enabled ? () => send({'answer': index}) : null,
              child: Text(answer),
            ),
        ] else ...[
          Text(
            'اختر ${choices[round.target]}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _gold, fontSize: 24),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final (index, choice) in choices.indexed)
                OutlinedButton(
                  onPressed: enabled ? () => send({'choice': index}) : null,
                  child: Text(choice, style: const TextStyle(fontSize: 23)),
                ),
            ],
          ),
        ],
      ],
      if (players.contains(widget.service.uid))
        TextButton(
          onPressed: _busy
              ? null
              : () => _act(() => widget.service.close(data['id'] as String)),
          child: Text(round.finished ? 'إغلاق الطاولة' : 'إنهاء المباراة'),
        ),
    ];
  }

  Widget _royalPlayer(
    int seat,
    String uid, {
    int? score,
    int? seconds,
    bool active = false,
    bool winner = false,
    VoidCallback? onTap,
  }) => FutureBuilder<RoomGameData?>(
    future: uid.isEmpty ? null : _profile(uid),
    builder: (context, snapshot) => RoyalCarromPlayer(
      number: seat + 1,
      name: uid.isEmpty
          ? 'انضم'
          : uid == widget.service.uid
          ? 'أنت'
          : snapshot.data?['displayName'] as String? ?? 'لاعب',
      score: score,
      seconds: seconds,
      active: active,
      winner: winner,
      onTap: onTap,
    ),
  );

  Widget _playerRow(Iterable<Widget> items) => Row(
    children: [
      for (final (index, item) in items.indexed) ...[
        if (index > 0) const SizedBox(width: 8),
        Expanded(child: item),
      ],
    ],
  );

  List<Widget> _matchPool(RoomGameData data, RoomEightBall game) {
    final players = RoomGameService.players(data);
    final uid = widget.service.uid;
    final seat = uid == null ? -1 : players.indexOf(uid);
    final seconds = _remaining;
    final enabled =
        !_busy &&
        !game.finished &&
        !game.moving &&
        game.index == _poolShots.length &&
        players[game.turn] == uid &&
        (seconds ?? 0) > 0;
    final status = game.finished
        ? (game.winner == null
              ? 'انتهت المباراة بالتعادل'
              : game.winner == seat
              ? 'فزت بالمباراة'
              : 'انتهت المباراة')
        : game.moving
        ? 'الكرات تتحرك…'
        : enabled
        ? 'دورك · المس الطاولة لتحديد الاتجاه'
        : 'بانتظار تسديدة اللاعب الآخر';
    return [
      _playerRow([
        for (final (seat, player) in players.indexed)
          _player(
            player,
            score: 7 - game.remaining(seat),
            active: !game.finished && game.turn == seat,
            winner: game.winner == seat,
          ),
      ]),
      const SizedBox(height: 12),
      RoomEightBallBoard(
        game: game,
        aim: _poolAim,
        repaint: _boardRepaint,
        onAim: enabled ? (aim) => setState(() => _poolAim = aim) : null,
      ),
      const SizedBox(height: 8),
      Text(status, textAlign: TextAlign.center),
      if (seat >= 0 && !game.finished)
        Text(
          seat == 0 ? 'كراتك السادة ‎(1–7)' : 'كراتك المخططة ‎(9–15)',
          textAlign: TextAlign.center,
        ),
      if (!game.finished) ...[
        if (seconds != null)
          Text('$seconds ثانية', textAlign: TextAlign.center),
        Slider(
          value: _poolPower,
          min: .12,
          onChanged: enabled
              ? (power) => setState(() => _poolPower = power)
              : null,
          semanticFormatterCallback: (value) =>
              'قوة التسديدة ${(value * 100).round()}',
        ),
        FilledButton(
          onPressed: !enabled
              ? null
              : () {
                  final force = _poolAim * (_poolPower * 1000);
                  unawaited(
                    _act(
                      () => widget.service.play(
                        data['id'] as String,
                        game.index,
                        {'dx': force.dx.round(), 'dy': force.dy.round()},
                      ),
                    ),
                  );
                },
          child: const Text('سدّد'),
        ),
      ],
      if (players.contains(uid))
        TextButton(
          onPressed: _busy
              ? null
              : () => _act(() => widget.service.close(data['id'] as String)),
          child: Text(game.finished ? 'إغلاق الطاولة' : 'إنهاء المباراة'),
        ),
    ];
  }

  List<Widget> _match(RoomGameData data, RoomCarromGame game) {
    final players = RoomGameService.players(data);
    final uid = widget.service.uid;
    final viewerSeat = uid == null ? -1 : players.indexOf(uid);
    final remaining = _remaining;
    final finished = game.finished;
    final current = players[game.turn];
    final enabled =
        !_busy &&
        !_replayingCarrom &&
        !game.moving &&
        !finished &&
        current == uid &&
        remaining != null &&
        remaining > 0 &&
        game.nextShot == _shots.length;
    final defaultAim = Offset(
      RoomCarromGame.size / 2 - _strikerX,
      RoomCarromGame.size / 2 - RoomCarromGame.baseline,
    );
    final buttonAim = _carromAim ?? defaultAim;
    void shoot(Offset aim) {
      if (!enabled || _remaining == 0 || aim.dy > -5) return;
      unawaited(
        _act(
          () => widget.service.shoot(
            data['id'] as String,
            game.nextShot,
            CarromShot(_strikerX, aim.dx.round(), aim.dy.round()),
          ),
        ),
      );
    }

    final results = [
      for (var seat = 0; seat < players.length; seat++) game.teamScore(seat),
    ];
    final best = results.reduce(math.max);
    final tied = game.hasTeams
        ? results[0] == results[1]
        : results.where((score) => score == best).length > 1;
    final cards = [
      for (final (seat, player) in players.indexed)
        _royalPlayer(
          seat,
          player,
          score: game.scores[seat],
          active: !finished && seat == game.turn,
          seconds: !finished && !game.moving && seat == game.turn
              ? remaining
              : null,
          winner: finished && results[seat] == best,
        ),
    ];
    return [
      RoyalCarromModes(selected: players.length),
      _playerRow(cards.take(2)),
      const SizedBox(height: 9),
      AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final scale = bounds.maxWidth / _CarromBoard.artSize;
            final strikerPoint = game.viewStriker(
              _strikerX.toDouble(),
              viewerSeat: viewerSeat,
            );
            final striker = _CarromBoard.artPoint(strikerPoint) * scale;
            final touchSize = math.max(48.0, 64 * scale);
            return Stack(
              fit: StackFit.expand,
              children: [
                _CarromSurface(
                  painter: _CarromBoard(
                    game: game,
                    strikerX: _strikerX,
                    viewerSeat: viewerSeat,
                    aim: enabled ? (_pull ?? buttonAim) : null,
                    repaint: _boardRepaint,
                  ),
                ),
                if (enabled)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (event) {
                      final direction = event.localPosition - striker;
                      if (direction.dy < 0) {
                        setState(() => _carromAim = direction);
                      }
                    },
                  ),
                if (enabled)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: striker,
                      width: touchSize,
                      height: touchSize,
                    ),
                    child: CarromStrikerControl(
                      boardScale: 1 / (scale * _CarromBoard.artScale),
                      onAim: (aim) => setState(() => _pull = aim),
                      onRelease: shoot,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      if (cards.length > 2) ...[
        const SizedBox(height: 9),
        _playerRow(cards.skip(2)),
      ],
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: FutureBuilder<RoomGameData?>(
          future: _profile(current),
          builder: (context, snapshot) => Text(
            _replayingCarrom
                ? 'جارٍ تحديث لوحة الكيرم'
                : finished
                ? (tied ? 'انتهت بالتعادل' : 'انتهت المباراة')
                : game.moving
                ? 'الضربة جارية'
                : current == uid
                ? 'اسحب المضرب ثم أفلت للتسديد'
                : 'دور ${snapshot.data?['displayName'] ?? 'اللاعب التالي'}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: royalCarromInk, fontSize: 16),
          ),
        ),
      ),
      if (game.hasTeams)
        Text(
          'الفريق الأول ${results[0]}  ·  الفريق الثاني ${results[1]}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: royalCarromGold,
            fontWeight: FontWeight.w800,
          ),
        ),
      if (!finished) ...[
        Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  const Text('موضع القرص'),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      value: _strikerX.toDouble(),
                      min: RoomCarromGame.minX.toDouble(),
                      max: RoomCarromGame.maxX.toDouble(),
                      activeColor: royalCarromGold,
                      semanticFormatterCallback: (value) =>
                          'موضع القرص ${value.round()}',
                      onChanged: !enabled || _pull != null
                          ? null
                          : (value) => setState(() {
                              _strikerX = value.round();
                              _carromAim = null;
                            }),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  const Text('قوة التسديدة'),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      value: _carromPower,
                      min: 10,
                      max: 100,
                      activeColor: royalCarromGold,
                      semanticFormatterCallback: (value) =>
                          'قوة التسديدة ${value.round()}',
                      onChanged: !enabled || _pull != null
                          ? null
                          : (value) => setState(() => _carromPower = value),
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFF3CB7D),
                foregroundColor: const Color(0xFF282018),
              ),
              onPressed: !enabled || _pull != null
                  ? null
                  : () {
                      final strength =
                          RoomCarromGame.maxPull * _carromPower / 100;
                      final aim = buttonAim / buttonAim.distance * strength;
                      shoot(Offset(aim.dx, math.min(-5, aim.dy)));
                    },
              child: const Text('سدّد'),
            ),
          ],
        ),
        if (enabled && _pull != null)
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
  Widget build(BuildContext context) =>
      _CarromSurface(painter: _CarromBoard(game: RoomCarromGame(2)));
}

class _CarromSurface extends StatelessWidget {
  const _CarromSurface({required this.painter});
  final _CarromBoard painter;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(
          child: Stack(fit:StackFit.expand,children:[
            Image(
            image: AssetImage('assets/games/carrom-mobile-board.webp'),
            fit: BoxFit.fill,
            excludeFromSemantics: true,
          ),
            ThemedBoard('carrom',opacity:.78,child:SizedBox.expand()),
          ])),
        RepaintBoundary(child: CustomPaint(painter: painter)),
      ],
    ),
  );
}

class _CarromBoard extends CustomPainter {
  const _CarromBoard({
    required this.game,
    this.strikerX = 160,
    this.viewerSeat = -1,
    this.aim,
    super.repaint,
  });

  final RoomCarromGame game;
  final int strikerX;
  final int viewerSeat;
  final Offset? aim;

  static const artSize = 640.0;
  // Align the existing room physics pockets (19 and 301) with the artwork
  // pockets (59 and 581) while keeping the same coordinates for all clients.
  static const artScale = (581.0 - 59.0) / (301.0 - 19.0);

  static Offset artPoint(CarromPoint point) =>
      Offset(59 + (point.x - 19) * artScale, 59 + (point.y - 19) * artScale);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / artSize, size.height / artSize);

    if (aim case final direction? when direction.distance > 1) {
      final start = artPoint(
        game.viewStriker(strikerX.toDouble(), viewerSeat: viewerSeat),
      );
      final unit = direction / direction.distance;
      final line = Paint()
        ..color = const Color(0xFF683B25)
        ..strokeWidth = 2;
      for (var distance = 0.0; distance < 120; distance += 11) {
        canvas.drawLine(
          start + unit * distance,
          start + unit * (distance + 5),
          line,
        );
      }
    }

    for (final piece in game.pieces.where((piece) => !piece.pocketed)) {
      final kind = piece.kind;
      final (point, radius) = kind == CarromPieceKind.striker
          ? (
              game.moving
                  ? game.viewPoint(piece.position, viewerSeat: viewerSeat)
                  : game.viewStriker(
                      strikerX.toDouble(),
                      viewerSeat: viewerSeat,
                    ),
              14.0,
            )
          : (game.viewPoint(piece.position, viewerSeat: viewerSeat), 11.0);
      final center = artPoint(point);
      final fill = switch (kind) {
        CarromPieceKind.ivory => const Color(0xFFF1DFAC),
        CarromPieceKind.charcoal => const Color(0xFF292C27),
        CarromPieceKind.queen => const Color(0xFFA92F36),
        CarromPieceKind.striker => const Color(0xFFF9D188),
      };
      final dark = kind == CarromPieceKind.charcoal;
      canvas.drawCircle(
        center + const Offset(1.5, 3),
        radius + 1.5,
        Paint()..color = const Color(0x60352214),
      );
      canvas.drawCircle(center, radius, Paint()..color = fill);
      final ring = Paint()
        ..color = const Color(0xFF322619)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(center, radius, ring);
      ring
        ..color = dark ? const Color(0xFF938368) : const Color(0xFF906339)
        ..strokeWidth = 1.1;
      canvas.drawCircle(center, radius - 3, ring);
      ring
        ..color = dark ? const Color(0xFF595648) : const Color(0x7AFFF0B1)
        ..strokeWidth = .8;
      canvas.drawCircle(center, radius - 5, ring);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CarromBoard oldDelegate) => true;
}
