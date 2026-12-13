// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../games/room_carrom_game.dart';
import '../games/room_game_round.dart';
import '../services/room_game_service.dart';
import '../widgets/carrom_striker_control.dart';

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
  RoomGameRound? _round;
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
      _round = playable && _kind != RoomGame.carrom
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
        _stopAnimation();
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
    return (RoomCarromGame.turnSeconds - passed ~/ 1000).clamp(
      0,
      RoomCarromGame.turnSeconds,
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
    final round = _round;
    final table = _data;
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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _wine,
        appBar: AppBar(
          title: Text(_kind.title),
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
    final free = RoomGameService.slots.where((slot) => seats[slot] == '');
    void join(String slot) {
      setState(() => _spectating = false);
      unawaited(_act(() => widget.service.seat(id, slot)));
    }

    return [
      if (_kind == RoomGame.carrom)
        const _CarromBoardPreview()
      else
        const Icon(Icons.sports_esports_rounded, size: 112, color: _gold),
      const SizedBox(height: 16),
      Text(
        _spectating && !joined
            ? 'أنت تشاهد · ${seated.length} / $target'
            : '${seated.length} / $target لاعبين',
        textAlign: TextAlign.center,
        style: const TextStyle(color: _gold, fontSize: 18),
      ),
      const Text(
        'تبدأ المباراة تلقائيًا عند اكتمال العدد',
        textAlign: TextAlign.center,
        style: TextStyle(color: _gold),
      ),
      if (data['owner'] == uid)
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            const Text('عدد اللاعبين', style: TextStyle(color: _gold)),
            for (final count in [2, 3, 4])
              ChoiceChip(
                label: Text(['٢', '٣', '٤'][count - 2]),
                selected: count == target,
                onSelected: _busy || count < seated.length
                    ? null
                    : (_) => _act(() => widget.service.setTarget(id, count)),
              ),
          ],
        ),
      const SizedBox(height: 14),
      Row(
        children: [
          for (final (index, slot) in RoomGameService.slots.indexed)
            Expanded(
              child: _seat(
                index,
                seats[slot] as String,
                seats[slot] == '' && !_busy ? () => join(slot) : null,
              ),
            ),
        ],
      ),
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
          for (final score in round.scores)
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
    void shoot(Offset aim) {
      if (_remaining == 0) return;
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
    return [
      if (game.hasTeams)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'الفريق الأول ${results[0]}  ·  الفريق الثاني ${results[1]}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _gold, fontWeight: FontWeight.w800),
          ),
        ),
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
                  winner: finished && results[index] == best,
                ),
              ),
              if (index + 1 < players.length) ...[
                const SizedBox(width: 7),
                Expanded(
                  child: _player(
                    players[index + 1],
                    score: game.scores[index + 1],
                    active: !finished && index + 1 == game.turn,
                    winner: finished && results[index + 1] == best,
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
            final scale = bounds.maxWidth / RoomCarromGame.size;
            final strikerPoint = game.viewStriker(
              _strikerX.toDouble(),
              viewerSeat: viewerSeat,
            );
            final striker = Offset(strikerPoint.x, strikerPoint.y) * scale;
            final touchSize = math.max(48.0, 64 * scale);
            return Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _CarromBoard(
                      game: game,
                      strikerX: _strikerX,
                      viewerSeat: viewerSeat,
                      aim: enabled ? _pull : null,
                      repaint: _boardRepaint,
                    ),
                  ),
                ),
                if (enabled)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: striker,
                      width: touchSize,
                      height: touchSize,
                    ),
                    child: CarromStrikerControl(
                      boardScale: 1 / scale,
                      onAim: (aim) => setState(() => _pull = aim),
                      onRelease: shoot,
                    ),
                  ),
              ],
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
          onChanged: !enabled || _pull != null
              ? null
              : (value) => setState(() => _strikerX = value.round()),
        ),
        Text(
          enabled
              ? 'اسحب المضرب للأسفل وأفلت للتسديد.'
              : 'انتظر دورك أو تابع المباراة.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _gold),
        ),
        FilledButton.icon(
          onPressed: !enabled || _pull != null
              ? null
              : () {
                  const center = RoomCarromGame.size / 2;
                  final aim = Offset(
                    center - _strikerX,
                    center - RoomCarromGame.baseline,
                  );
                  shoot(aim / aim.distance * 72);
                },
          icon: const Icon(Icons.sports_esports_outlined),
          label: const Text('اضرب نحو الوسط'),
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
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 210,
      child: CustomPaint(painter: _CarromBoard(game: RoomCarromGame(2))),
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
      final pointOnBoard = piece.kind == CarromPieceKind.striker && !game.moving
          ? game.viewStriker(strikerX.toDouble(), viewerSeat: viewerSeat)
          : game.viewPoint(piece.position, viewerSeat: viewerSeat);
      final point = Offset(pointOnBoard.x, pointOnBoard.y);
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
