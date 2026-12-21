// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../services/wheel_wallet_service.dart';

part 'space_wheel_result_widgets.dart';

class SpaceWheelScreen extends StatefulWidget {
  const SpaceWheelScreen({super.key});

  static const roundsUrl = String.fromEnvironment(
    'SPACE_WHEEL_URL',
    defaultValue: kReleaseMode
        ? 'wss://roqksa-space-wheel.j222j2222.workers.dev/rounds'
        : '',
  );
  static const artwork = 'assets/games/space-wheel.webp';

  @override
  State<SpaceWheelScreen> createState() => _SpaceWheelScreenState();
}

class _SpaceWheelScreenState extends State<SpaceWheelScreen>
    with SingleTickerProviderStateMixin {
  static const _gold = Color(0xFFFFD75D);
  static const _green = Color(0xFFB4FF59);
  static const _roundSeconds = 13;
  static const _spinMilliseconds = 1360;
  static const _resultDuration = Duration(seconds: 5);
  static const _frameInterval = Duration(milliseconds: 32);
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
  static const _wallet = WheelWalletService();
  bool _autoConfirm = false;
  String? _ownerUid;
  int? _ownerPreview;
  int? _requestedPreviewRound;
  int _sharedSpinMilliseconds = _spinMilliseconds;
  bool _walletReady = false;
  bool _walletBusy = false;
  int _walletRound = 0;
  String? _walletError;
  final _serverClock = Stopwatch();
  final _practiceClock = Stopwatch();
  final _history = <int>[];
  final _lastResults = <int>[];
  int? _recordedRound;
  int? _resultRound;
  _RoundReport? _report;
  Timer? _resultTimer;
  late final _winnerPulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );
  final _sessionRandom = Random.secure();
  late final _session = List.generate(
    16,
    (_) => _sessionRandom.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _socketEvents;
  Timer? _reconnect;
  Timer? _handshake;
  int _retrySeconds = 1;
  int? _roundId;
  int? _winner;
  int _serverTime = 0;
  int _opensAt = 0;
  int _closesAt = 0;
  bool _online = false;
  bool get _shared => SpaceWheelScreen.roundsUrl.isNotEmpty;
  bool get _canPick =>
      !_spinning &&
      (!_shared ||
          (_online &&
              _secondsRemaining > 0 &&
              _walletReady &&
              !_walletBusy &&
              _walletRound == 0));
  Timer? _countdownTimer;
  Timer? _spinTimer;
  Timer? _spinDeadline;
  Timer? _holdTimer;
  int _secondsRemaining = _roundSeconds;
  int _points = 100000;
  int _stake = 10;
  Map<int, int> _picks = {};
  int get _committed =>
      _picks.values.fold(0, (total, amount) => total + amount);
  int? _highlight;
  bool _spinning = false;
  String _status = 'اختر كابينتك';

  @override
  void initState() {
    super.initState();
    if (_shared) {
      _secondsRemaining = 0;
      unawaited(_readOwnerRole());
      _connect();
      _countdownTimer = Timer.periodic(
        _frameInterval,
        (_) => _updateSharedClock(),
      );
    } else {
      _beginCountdown();
    }
  }

  Future<void> _readOwnerRole() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final token = await user?.getIdTokenResult();
      if (!mounted || token?.claims?['roqksaOwner'] != true) return;
      _ownerUid = user?.uid;
      _requestOwnerPreview();
    } catch (_) {
      // The public wheel can still run if account information is unavailable.
    }
  }

  void _requestOwnerPreview() {
    final id = _roundId;
    if (!_spinning || id == null || _requestedPreviewRound == id ||
        _ownerUid == null || FirebaseAuth.instance.currentUser?.uid != _ownerUid) {
      return;
    }
    _requestedPreviewRound = id;
    unawaited(_loadOwnerPreview(id));
  }

  Future<void> _loadOwnerPreview(int id) async {
    try {
      final preview = await _wallet.ownerPreview(id);
      final winner = preview['winner'];
      if (!mounted || !_spinning || _roundId != id || preview['id'] != id ||
          !_validCabin(winner) || FirebaseAuth.instance.currentUser?.uid != _ownerUid) {
        return;
      }
      setState(() => _ownerPreview = winner as int);
    } catch (_) {
      // The preview is optional and expires when the result is revealed.
    }
  }

  void _connect() {
    final socket = WebSocketChannel.connect(
      Uri.parse(SpaceWheelScreen.roundsUrl),
      protocols: ['roqksa-wheel-v1', 'session.$_session'],
    );
    _socket = socket;
    _handshake = Timer(const Duration(seconds: 8), () => _disconnected(socket));
    unawaited(socket.ready.catchError((Object _) => _disconnected(socket)));
    _socketEvents = socket.stream.listen(
      (event) {
        if (identical(_socket, socket) && event is String) _acceptRound(event);
      },
      onError: (Object _) => _disconnected(socket),
      onDone: () => _disconnected(socket),
    );
  }

  void _disconnected(WebSocketChannel socket) {
    if (!mounted || !identical(_socket, socket)) return;
    _socket = null;
    _stopHold();
    _handshake?.cancel();
    unawaited(_socketEvents?.cancel());
    unawaited(socket.sink.close());
    setState(() {
      _online = false;
      _spinning = false;
      _secondsRemaining = 0;
      _highlight = _history.firstOrNull;
    });
    _reconnect = Timer(Duration(seconds: _retrySeconds), _connect);
    _retrySeconds = min(_retrySeconds * 2, 16);
  }

  void _acceptRound(String message) {
    final Object? data;
    try {
      data = jsonDecode(message);
    } on FormatException {
      return;
    }
    if (data is! Map<String, dynamic>) return;
    final id = data['id'];
    final now = data['now'];
    final opens = data['opensAt'];
    final closes = data['closesAt'];
    final winner = data['winner'];
    final history = data['history'];
    final autoConfirm = data['autoConfirm'] == true;
    final spinDuration = data['spinDuration'];
    final winnerRevealed = _winner == null && winner is int;
    if (id is! int ||
        now is! int ||
        opens is! int ||
        closes is! int ||
        closes <= opens ||
        (winner != null && !_validCabin(winner))) {
      return;
    }
    final newRound = id != _roundId;
    final watchedRound = _roundId != null;
    final syncWallet =
        !_online || !_walletReady ||
        ((winnerRevealed || (newRound && now >= opens)) && _walletRound != 0);
    if (newRound) _stopHold();
    _handshake?.cancel();
    _retrySeconds = 1;
    if (newRound && now < opens) _winnerPulse.stop();
    _serverClock
      ..reset()
      ..start();
    setState(() {
      _online = true;
      _autoConfirm = autoConfirm;
      _roundId = id;
      _serverTime = now;
      _opensAt = opens;
      _closesAt = closes;
      if (newRound) {
        _picks = {};
        _ownerPreview = null;
      }
      if (spinDuration is int && spinDuration > 0) {
        _sharedSpinMilliseconds = spinDuration;
      }
      _winner = winner as int?;
      if (history is List) {
        _lastResults
          ..clear()
          ..addAll(history.where(_validCabin).cast<int>().take(8));
        if (now < opens) {
          // The newest entry is the result playing on the wheel now.
          _history
            ..clear()
            ..addAll(winner == null ? _lastResults : _lastResults.skip(1));
        } else if (_recordedRound == id) {
          _history
            ..clear()
            ..addAll(_lastResults);
        }
      }
      _highlight = _highlightAt(now);
      _spinning = now < opens;
      _secondsRemaining = _remainingAt(now);
      if (!_spinning) _rememberWinner(_winner, showReport: watchedRound);
      if (newRound || syncWallet || winnerRevealed) {
        _status = winner is int ? _cabins[winner].name : 'اختر كابينتك';
      }
    });
    _requestOwnerPreview();
    if (syncWallet && !_walletBusy) unawaited(_syncWallet());
  }

  Future<void> _syncWallet({bool confirm = false}) async {
    final id = _roundId;
    final startedDuringSpin = _spinning;
    if (_walletBusy ||
        (confirm && (id == null || !_canPick || _picks.isEmpty))) {
      return;
    }
    _stopHold();
    setState(() {
      _walletBusy = true;
      _walletError = null;
    });
    try {
      final data = confirm
          ? await _wallet.pick(id!, Map.of(_picks))
          : await _wallet.state();
      if (!mounted) return;
      final balance = data['balance'] as int;
      final pendingRound = data['roundId'] as int;
      final reserved = data['reserved'] as int;
      final prize = data['prize'] as int;
      final settled = data['settledRound'] as int;
      setState(() {
        _walletReady = true;
        _points = balance + (pendingRound == _roundId ? reserved : 0);
        _walletRound = pendingRound;
        if (_stake <= 0 || _stake > _points) {
          _stake = min(_points, _tiers.first);
        }
        if (pendingRound == _roundId) {
          final picks = data['picks'] as Map<String, dynamic>;
          _picks = picks.map(
            (index, value) => MapEntry(int.parse(index), value as int),
          );
          _status = 'تم التثبيت';
        } else if (settled == (_roundId ?? 0) - 1 &&
            prize > 0 &&
            _winner != null) {
          _status = '${_cabins[_winner!].name}\n+$prize كونز';
        }
      });
    } on StateError catch (error) {
      if (mounted) setState(() => _walletError = error.message);
    } catch (_) {
      if (mounted)
        setState(() => _walletError = 'تعذر تحديث المحفظة. حاول مجددًا.');
    } finally {
      if (mounted) {
        setState(() => _walletBusy = false);
        if ((id != _roundId || (startedDuringSpin && !_spinning)) &&
            (_walletRound != 0 || !_walletReady)) {
          unawaited(_syncWallet());
        }
      }
    }
  }

  bool _validCabin(Object? value) =>
      value is int && value >= 0 && value < _cabins.length;

  int _remainingAt(int now) =>
      max(0, ((_closesAt - max(now, _opensAt)) / 1000).ceil());

  int _spinHighlight(int winner, int elapsed, [int duration = _spinMilliseconds]) {
    final progress = (elapsed / duration).clamp(0.0, 1.0);
    final steps = 2 * _cabins.length + winner;
    final position = ((1 - pow(1 - progress, 4)) * steps).floor();
    return position % _cabins.length;
  }

  int? _highlightAt(int now) => now < _opensAt
      ? _spinHighlight(
          _winner ?? (_roundId ?? 0) % _cabins.length,
          now - (_opensAt - _sharedSpinMilliseconds),
          _sharedSpinMilliseconds,
        )
      : _winner;

  void _rememberWinner(
    int? index, {
    bool showReport = true,
    int? bet,
    int? won,
  }) {
    if (index == null || _recordedRound == _roundId) return;
    _recordedRound = _roundId;
    _history.insert(0, index);
    if (_lastResults.isNotEmpty && _shared) {
      _history
        ..clear()
        ..addAll(_lastResults);
    }
    if (_history.length > 8) _history.removeLast();
    _winnerPulse.repeat(reverse: true);
    final id = _roundId;
    if (!showReport || id == null) return;
    _resultRound = id;
    _report = _RoundReport(
      index,
      bet: bet,
      won: won,
      leaders: _shared ? null : [],
    );
    _resultTimer?.cancel();
    if (_shared && id > 1) {
      unawaited(_loadReport(id));
    } else {
      _resultTimer = Timer(_resultDuration, _dismissReport);
    }
  }

  void _dismissReport() {
    _resultTimer?.cancel();
    if (mounted) setState(() => _report = null);
  }

  Future<void> _loadReport(int id) async {
    try {
      final data = await _wallet.result(id - 1);
      if (!mounted || _resultRound != id || _report == null) return;
      final leaders = (data['leaders'] as List)
          .cast<Map<String, dynamic>>()
          .map(
            (row) => (
              name: row['name'] as String,
              photo: row['photo'] as String,
              won: row['won'] as int,
            ),
          )
          .toList();
      setState(() {
        _report = _RoundReport(
          data['winner'] as int,
          name: data['name'] as String? ??
              FirebaseAuth.instance.currentUser?.displayName ?? 'عضو',
          bet: data['bet'] as int?,
          won: data['won'] as int,
          leaders: leaders,
        );
      });
    } catch (_) {
      if (!mounted || _resultRound != id || _report == null) return;
      setState(
        () => _report = _RoundReport(_report!.winner, unavailable: true),
      );
    } finally {
      if (mounted && _resultRound == id && _report != null) {
        _resultTimer = Timer(_resultDuration, _dismissReport);
      }
    }
  }

  String get _centerStatus {
    if (_spinning) {
      final preview = _ownerPreview;
      if (preview != null && FirebaseAuth.instance.currentUser?.uid == _ownerUid) {
        return 'النتيجة للمالك\n${_cabins[preview].name}';
      }
      return 'العجلة تدور…';
    }
    if (_shared && !_online || _secondsRemaining == 0) {
      return _history.isEmpty
          ? '—'
          : 'آخر نتيجة\n${_cabins[_history.first].name}';
    }
    return '$_secondsRemaining ث\n$_status';
  }

  void _updateSharedClock() {
    if (!_online) return;
    final now = _serverTime + _serverClock.elapsedMilliseconds;
    final socket = _socket;
    if (now > _closesAt + 3000 && socket != null) {
      _disconnected(socket);
      return;
    }
    final remaining = _remainingAt(now);
    final spinning = now < _opensAt;
    final highlight = spinning || _spinning ? _highlightAt(now) : _highlight;
    if (remaining != _secondsRemaining ||
        spinning != _spinning ||
        highlight != _highlight) {
      setState(() {
        _secondsRemaining = remaining;
        _spinning = spinning;
        _highlight = highlight;
        if (!spinning) _rememberWinner(_winner);
      });
    }
  }

  void _selectStake(int stake) => setState(() => _stake = stake);

  Future<void> _editAmount({int? cabin}) async {
    final currentRound = _roundId;
    final maximum = cabin == null
        ? _points
        : _points - _committed + (_picks[cabin] ?? 0);
    var amountText = '${cabin == null ? _stake : _picks[cabin] ?? _stake}';
    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        int? readAmount() {
          const arabic = '٠١٢٣٤٥٦٧٨٩';
          const persian = '۰۱۲۳۴۵۶۷۸۹';
          return int.tryParse(
            amountText.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
              final digit = match[0]!;
              final index = arabic.indexOf(digit);
              return (index < 0 ? persian.indexOf(digit) : index).toString();
            }),
          );
        }

        final form = GlobalKey<FormState>();
        void confirm() {
          if (form.currentState!.validate()) {
            Navigator.of(dialogContext).pop(readAmount());
          }
        }

        return AlertDialog(
          title: Text(cabin == null ? 'مبلغ مخصص' : _cabins[cabin].name),
          content: Form(
            key: form,
            child: TextFormField(
              autofocus: true,
              initialValue: amountText,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹]')),
              ],
              decoration: InputDecoration(labelText: 'المبلغ المتاح $maximum'),
              onChanged: (value) => amountText = value,
              onFieldSubmitted: (_) => confirm(),
              validator: (_) {
                final value = readAmount();
                return value == null || value < 1 || value > maximum
                    ? 'أدخل مبلغًا من 1 إلى $maximum'
                    : null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(onPressed: confirm, child: const Text('اختيار')),
          ],
        );
      },
    );
    if (!mounted || amount == null) return;
    if (cabin == null) {
      _selectStake(amount);
    } else if (_canPick && currentRound == _roundId) {
      _setPick(cabin, amount);
    }
  }

  void _refill() {
    setState(() {
      _points = 100000;
      _stake = _tiers.first;
    });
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
    _spinDeadline?.cancel();
    _resultTimer?.cancel();
    _winnerPulse.dispose();
    _stopHold();
    _reconnect?.cancel();
    _handshake?.cancel();
    final socket = _socket;
    _socket = null;
    unawaited(_socketEvents?.cancel());
    unawaited(socket?.sink.close());
    super.dispose();
  }

  bool _setPick(int index, int amount) {
    final picks = Map<int, int>.of(_picks);
    if (amount == 0) {
      picks.remove(index);
    } else {
      picks[index] = amount;
    }
    final total = picks.values.fold(0, (sum, value) => sum + value);
    if (picks.length > 4 || total > _points) {
      setState(
        () => _status = picks.length > 4 ? 'الحد أربع كبائن' : 'الرصيد لا يكفي',
      );
      return false;
    }
    if (_highlight != null) _winnerPulse.stop();
    setState(() {
      _picks = picks;
      _highlight = null;
      _status = picks.isEmpty ? 'اختر كابينتك' : '${picks.length} من 4';
    });
    if (_shared && _autoConfirm && picks.isNotEmpty) {
      unawaited(_syncWallet(confirm: true));
    }
    return true;
  }

  bool _addStake(int index, int amount) {
    if (!_canPick || amount <= 0) return false;
    final previous = _picks[index] ?? 0;
    return _setPick(index, previous + amount);
  }

  void _startHold(int index) {
    _stopHold();
    final amount = _stake;
    final round = _roundId;
    if (!_addStake(index, amount) || _autoConfirm) return;
    _holdTimer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (round != _roundId || !_addStake(index, amount)) _stopHold();
    });
  }

  void _stopHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  void _spin() {
    _stopHold();
    final stake = _committed;
    final winner = _random.nextInt(_cabins.length);
    final prize = min(
      9007199254740991,
      (_picks[winner] ?? 0) * _cabins[winner].multiplier,
    );

    setState(() {
      _points -= stake;
      _picks = {};
      _roundId = (_roundId ?? 0) + 1;
      _spinning = true;
      _highlight = 0;
      _status = 'العجلة تدور…';
    });
    _winnerPulse.stop();
    _practiceClock
      ..reset()
      ..start();
    _spinTimer = Timer.periodic(_frameInterval, (timer) {
      final elapsed = _practiceClock.elapsedMilliseconds;
      final highlight = _spinHighlight(winner, elapsed);
      if (highlight != _highlight) setState(() => _highlight = highlight);
    });
    _spinDeadline = Timer(const Duration(milliseconds: _spinMilliseconds), () {
      _spinTimer?.cancel();
      _practiceClock.stop();
      setState(() {
        _highlight = winner;
        _rememberWinner(winner, bet: stake, won: prize);
        _points = min(9007199254740991, _points + prize);
        _spinning = false;
        _secondsRemaining = _roundSeconds;
        _status = prize > 0
            ? '${_cabins[winner].name}\n+$prize نقطة'
            : _cabins[winner].name;
      });
      _beginCountdown();
    });
  }

  Widget _cabinButton(int index) {
    final cabin = _cabins[index];
    final amount = _picks[index];
    final selected = amount != null;
    final highlighted = _highlight == index;
    final trail =
        _spinning &&
        _highlight != null &&
        (_highlight! - 1 + _cabins.length) % _cabins.length == index;
    final winning = !_spinning && highlighted;
    final border = winning
        ? const Color(0xFF00FFCC)
        : highlighted || trail
        ? _gold
        : _green;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: highlighted || selected
          ? BorderSide(color: border, width: highlighted ? 3 : 2)
          : BorderSide.none,
    );
    final surface = Semantics(
      button: true,
      label: '${cabin.name}، ${cabin.multiplier} أضعاف',
      selected: selected,
      value: amount?.toString(),
      child: GestureDetector(
        excludeFromSemantics: true,
        onLongPressStart: _canPick ? (_) => _startHold(index) : null,
        onLongPressEnd: (_) => _stopHold(),
        onLongPressCancel: _stopHold,
        child: Material(
          color: Colors.transparent,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _canPick ? () => _addStake(index, _stake) : null,
            child: SizedBox.expand(
              child: amount == null
                  ? null
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ExcludeSemantics(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            color: Color(0xE5210E3C),
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              '$amount',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _gold,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    Widget shine(double pulse) => AnimatedScale(
      scale: reducedMotion
          ? 1
          : winning
          ? 1.15 + .13 * pulse
          : highlighted
          ? 1.18
          : trail
          ? 1.07
          : 1,
      duration: Duration(milliseconds: reducedMotion || winning ? 0 : 100),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: Duration(milliseconds: reducedMotion || winning ? 0 : 100),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            if (winning)
              BoxShadow(
                color: Color.lerp(_gold, const Color(0xFF00FFCC), pulse)!,
                blurRadius: 20 + 25 * pulse,
              ),
            if (highlighted && !winning) ...[
              const BoxShadow(color: _gold, blurRadius: 25),
              const BoxShadow(color: Color(0xCCFF00FF), blurRadius: 45),
            ],
            if (trail)
              const BoxShadow(color: Color(0x80FFD75D), blurRadius: 12),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (highlighted || trail)
              ClipRRect(
                key: ValueKey(
                  highlighted
                      ? 'space-wheel-active-glow'
                      : 'space-wheel-trail-glow',
                ),
                borderRadius: BorderRadius.circular(18),
                child: _cabinArtwork(index),
              ),
            surface,
          ],
        ),
      ),
    );
    if (winning && !reducedMotion) {
      return AnimatedBuilder(
        animation: _winnerPulse,
        builder: (context, _) => shine(_winnerPulse.value),
      );
    }
    return shine(0);
  }

  Widget _cabinArtwork(int index) => LayoutBuilder(
    builder: (context, box) {
      final cabin = _cabins[index];
      final width = box.maxWidth / .174;
      final boardHeight = width * 1280 / 1086;
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: -width * (cabin.x - .087),
            top: -boardHeight * (cabin.y * 1448 / 1280 - .067),
            width: width,
            height: width * 1448 / 1086,
            child: Image.asset(
              SpaceWheelScreen.artwork,
              fit: BoxFit.fill,
              excludeFromSemantics: true,
            ),
          ),
        ],
      );
    },
  );

  Widget _coinButton(int value) {
    final enabled = _canPick && value <= _points;
    final selected = value == _stake;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Semantics(
          selected: selected,
          child: FilledButton(
            onPressed: enabled ? () => _selectStake(value) : null,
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
          title: const Text('عجلة همس الخليج'),
          backgroundColor: const Color(0xFF210E3C),
          foregroundColor: Colors.white,
          actions: [
            if (_shared)
              IconButton(
                tooltip: 'طريقة السحب',
                icon: const Icon(Icons.info_outline),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('طريقة السحب'),
                    content: const Text(
                      'يحسب الخادم الجوائز المحتملة من اختيارات الجولة المثبّتة. '
                      'حد الصرف هو 85% من إجمالي الجولة زائد 10% من الاحتياطي المتاح. '
                      'يُجرى سحب موزون بين الكبائن ضمن الحد. '
                      'إذا تجاوزت كل الكبائن الحد، تُختار الأقل تكلفة. '
                      'وزن البقرة 8 عند دخولها السحب.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إغلاق'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      children: [
                        AspectRatio(
                          aspectRatio: 1086 / 1047,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final height = width * 1280 / 1086;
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
                                  for (final index in [
                                    for (var i = 0; i < _cabins.length; i++)
                                      if (i != _highlight) i,
                                    if (_highlight != null) _highlight!,
                                  ])
                                    Positioned(
                                      key: ValueKey((
                                        'space-wheel-cabin',
                                        index,
                                      )),
                                      left: width * (_cabins[index].x - .087),
                                      top:
                                          height *
                                          (_cabins[index].y * 1448 / 1280 -
                                              .067),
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
                                            _centerStatus,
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
                          child: Row(
                            children: _tiers.map(_coinButton).toList(),
                          ),
                        ),
                        if (_shared &&
                            (!_autoConfirm || _walletRound == _roundId || _walletError != null))
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: FilledButton(
                              onPressed: _canPick && _picks.isNotEmpty
                                  ? () => unawaited(_syncWallet(confirm: true))
                                  : null,
                              child: Text(
                                _walletRound == _roundId
                                    ? 'تم تثبيت اختيارات الجولة'
                                    : 'تثبيت الاختيارات',
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  _shared
                                      ? _walletReady
                                            ? 'الرصيد: ${_points - (_walletRound == _roundId ? _committed : 0)}'
                                            : 'جارٍ تحميل الرصيد…'
                                      : 'نقاط اللعب المجانية: $_points',
                                  style: const TextStyle(
                                    color: _gold,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Text(
                                _spinning
                                    ? 'العجلة تدور'
                                    : _secondsRemaining > 0
                                    ? 'تبدأ خلال $_secondsRemaining ث'
                                    : 'بانتظار الجولة',
                                style: const TextStyle(
                                  color: _gold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const _PrizeChests(),
                        ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'المتبقي للتوزيع: ${_points - _committed}',
                                style: const TextStyle(color: _gold),
                              ),
                              TextButton(
                                onPressed: _canPick && _points > 0
                                    ? () => unawaited(_editAmount())
                                    : null,
                                child: const Text('مبلغ مخصص'),
                              ),
                            ],
                          ),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            children: [
                              for (final entry in _picks.entries)
                                InputChip(
                                  label: Text(
                                    '${_cabins[entry.key].name} · ${entry.value}',
                                  ),
                                  onPressed: _canPick
                                      ? () => unawaited(
                                          _editAmount(cabin: entry.key),
                                        )
                                      : null,
                                  onDeleted: _canPick
                                      ? () => _setPick(entry.key, 0)
                                      : null,
                                ),
                            ],
                          ),
                        ],
                        if (_shared) ...[
                          if (_walletBusy) const LinearProgressIndicator(),
                          if (_walletError != null)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                _walletError!,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          if (_walletReady && _points == 0)
                            const Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(
                                'لا يوجد رصيد مجاني متاح للعب في محفظتك.',
                              ),
                            ),
                          TextButton(
                            onPressed: _walletBusy
                                ? null
                                : () => unawaited(_syncWallet()),
                            child: const Text('تحديث رصيد المحفظة'),
                          ),
                        ],
                        if (!_shared && _points < _tiers.first && _canPick)
                          TextButton(
                            onPressed: _refill,
                            child: const Text('تجديد نقاط اللعب المجانية'),
                          ),
                        _WheelHistory(
                          results: _history,
                          nameOf: (index) => _cabins[index].name,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                        .animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  ),
                  child: _report == null
                      ? const SizedBox.shrink()
                      : _WheelResultPanel(
                          key: ValueKey(_resultRound),
                          round: _shared ? _resultRound! - 1 : _resultRound!,
                          report: _report!,
                          winnerName: _cabins[_report!.winner].name,
                          practice: !_shared,
                          onClose: _dismissReport,
                          visibleFor: _resultDuration,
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
