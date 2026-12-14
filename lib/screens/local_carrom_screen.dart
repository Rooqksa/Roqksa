// ignore_for_file: deprecated_member_use

part of 'room_game_screen.dart';

class LocalCarromScreen extends StatefulWidget {
  const LocalCarromScreen({super.key});

  @override
  State<LocalCarromScreen> createState() => _LocalCarromScreenState();
}

class _LocalCarromScreenState extends State<LocalCarromScreen>
    with SingleTickerProviderStateMixin {
  late final _ticker = createTicker(_animate);
  var _game = RoomCarromGame(2, seatSides: true);
  var _elapsed = Duration.zero;
  var _carry = 0.0;
  var _strikerX = (RoomCarromGame.size / 2).round();
  Offset? _aim;

  void _animate(Duration elapsed) {
    _carry += math.min((elapsed - _elapsed).inMicroseconds / 1000000, .1);
    _elapsed = elapsed;
    setState(() {
      while (_carry >= RoomCarromGame.stepTime && _game.moving) {
        _game.step();
        _carry -= RoomCarromGame.stepTime;
      }
      if (!_game.moving) {
        _ticker.stop();
        _strikerX = (RoomCarromGame.size / 2).round();
      }
    });
  }

  void _shoot(Offset aim) {
    if (_game.moving || _game.finished) return;
    setState(() {
      _aim = null;
      _elapsed = Duration.zero;
      _carry = 0;
      _game.start(CarromShot(_strikerX, aim.dx.round(), aim.dy.round()));
    });
    if (_game.moving) _ticker.start();
  }

  void _reset(int count) {
    _ticker.stop();
    setState(() {
      _game = RoomCarromGame(count, seatSides: true);
      _strikerX = (RoomCarromGame.size / 2).round();
      _aim = null;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !_game.moving && !_game.finished;
    final seat = _game.turn;
    final count = _game.scores.length;
    final best = List.generate(count, _game.teamScore).reduce(math.max);

    Widget players(int start, int end) => Row(
      children: [
        for (var i = start; i < end; i++) ...[
          if (i > start) const SizedBox(width: 8),
          Expanded(
            child: RoyalCarromPlayer(
              number: i + 1,
              name: 'اللاعب ${i + 1}',
              score: _game.scores[i],
              active: !_game.finished && i == seat,
              winner: _game.finished && _game.teamScore(i) == best,
            ),
          ),
        ],
      ],
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: royalCarromBackground,
        appBar: AppBar(
          foregroundColor: royalCarromInk,
          backgroundColor: royalCarromBackground,
          title: const Text('كيرم'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const RoyalCarromTitle(),
                      const SizedBox(height: 6),
                      const Text(
                        'لعب محلي على نفس الجهاز',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: royalCarromInk),
                      ),
                      RoyalCarromModes(
                        selected: count,
                        canSelect: (_) => !_game.moving,
                        onSelect: _reset,
                      ),
                      players(0, 2),
                      const SizedBox(height: 8),
                      AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, bounds) {
                            final scale = bounds.maxWidth / RoomCarromGame.size;
                            final point = _game.viewStriker(
                              _strikerX.toDouble(),
                              viewerSeat: seat,
                            );
                            final touch = math.max(48.0, 64 * scale);
                            return Stack(
                              key: const ValueKey('local-carrom-board'),
                              fit: StackFit.expand,
                              children: [
                                _CarromSurface(
                                  painter: _CarromBoard(
                                    game: _game,
                                    strikerX: _strikerX,
                                    viewerSeat: seat,
                                    aim: _aim,
                                  ),
                                ),
                                if (enabled)
                                  Positioned.fromRect(
                                    rect: Rect.fromCenter(
                                      center: Offset(point.x, point.y) * scale,
                                      width: touch,
                                      height: touch,
                                    ),
                                    child: CarromStrikerControl(
                                      boardScale: 1 / scale,
                                      onAim: (aim) =>
                                          setState(() => _aim = aim),
                                      onRelease: _shoot,
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      if (count == 4) ...[
                        const SizedBox(height: 8),
                        players(2, 4),
                      ],
                      const SizedBox(height: 9),
                      Text(
                        _game.finished
                            ? 'انتهت المباراة'
                            : _game.moving
                            ? 'الضربة جارية'
                            : 'دور اللاعب ${seat + 1} · اسحب المضرب ثم أفلت',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: royalCarromInk),
                      ),
                      if (_game.hasTeams)
                        Text(
                          'الفريق الأول ${_game.teamScore(0)} · الفريق الثاني ${_game.teamScore(1)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: royalCarromGold),
                        ),
                      Slider(
                        value: _strikerX.toDouble(),
                        min: RoomCarromGame.minX.toDouble(),
                        max: RoomCarromGame.maxX.toDouble(),
                        activeColor: royalCarromGold,
                        semanticFormatterCallback: (value) =>
                            'موضع القرص ${value.round()}',
                        onChanged: enabled && _aim == null
                            ? (value) =>
                                  setState(() => _strikerX = value.round())
                            : null,
                      ),
                      FilledButton.icon(
                        onPressed: enabled && _aim == null
                            ? () {
                                const center = RoomCarromGame.size / 2;
                                final direction = Offset(
                                  center - _strikerX,
                                  center - RoomCarromGame.baseline,
                                );
                                _shoot(
                                  direction /
                                      direction.distance *
                                      RoomCarromGame.maxPull.toDouble(),
                                );
                              }
                            : null,
                        icon: const Icon(Icons.sports_esports_outlined),
                        label: const Text('اضرب القرص'),
                      ),
                      TextButton(
                        onPressed: () => _reset(count),
                        child: const Text(
                          'إعادة اللعبة',
                          style: TextStyle(color: royalCarromGold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
