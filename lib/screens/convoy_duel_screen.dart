// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'convoy_prison_screen.dart';

const _worker = 'roqksa-agora.j222j2222.workers.dev';
const _gold = Color(0xFFFFDA89);
const _blueKing = 'assets/tribes/convoy-mounted-blue.webp';
const _redKing = 'assets/tribes/convoy-mounted-red.webp';
const _blueFoot = 'assets/tribes/convoy-foot-blue.webp';
const _redFoot = 'assets/tribes/convoy-foot-red.webp';
const _wagon = 'assets/tribes/convoy-wagon.webp';
const _gate = 'assets/tribes/convoy-arena-gate.webp';

class ConvoyDuelScreen extends StatefulWidget {
  const ConvoyDuelScreen({super.key, required this.tribeId, this.ambush = false});

  final String tribeId;
  final bool ambush;

  @override
  State<ConvoyDuelScreen> createState() => _ConvoyDuelScreenState();
}

class _ConvoyDuelScreenState extends State<ConvoyDuelScreen> {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _messages;
  Timer? _movementTimer;
  Offset _movement = Offset.zero;
  Map<String, dynamic>? _state;
  int? _side;
  String? _message;
  bool _waiting = false;
  bool _terminal = false;
  bool _showPrison = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _movementTimer?.cancel();
    unawaited(_messages?.cancel());
    unawaited(_channel?.sink.close());
    super.dispose();
  }

  Future<void> _connect() async {
    final member = FirebaseAuth.instance.currentUser;
    if (member == null) {
      setState(() => _message = 'سجّل الدخول للمبارزة.');
      return;
    }
    setState(() {
      _terminal = false;
      _showPrison = false;
      _waiting = true;
      _state = null;
      _side = null;
      _message = null;
    });
    try {
      final token = await member.getIdToken();
      final response = await http.post(
        Uri.https(_worker, '/convoy-duel/ticket'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'tribeId': widget.tribeId, 'ambush': widget.ambush}),
      ).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (FirebaseAuth.instance.currentUser?.uid != member.uid) {
        _connectionClosed('تغيّر الحساب أثناء الاتصال بالقافلة.');
        return;
      }
      final data = jsonDecode(response.body);
      if (response.statusCode != 200 || data is! Map || data['ticket'] is! String) {
        throw StateError(data is Map && data['error'] is String
            ? data['error'] as String
            : 'تعذّر بدء المبارزة.');
      }

      final channel = WebSocketChannel.connect(
        Uri(scheme: 'wss', host: _worker, path: '/convoy-duel/play',
          queryParameters: {'ticket': data['ticket'] as String}),
      );
      _channel = channel;
      _messages = channel.stream.listen(
        _receive,
        onError: (Object _) => _connectionClosed(),
        onDone: _connectionClosed,
      );
      await channel.ready.timeout(const Duration(seconds: 12));
    } on StateError catch (error) {
      _connectionClosed(error.message.toString());
    } catch (_) {
      _connectionClosed();
    }
  }

  void _connectionClosed([String message = 'انقطع الاتصال بمبارزة القافلة.']) {
    if (!mounted || _terminal) return;
    _movementTimer?.cancel();
    _movement = Offset.zero;
    unawaited(_channel?.sink.close());
    setState(() {
      _waiting = false;
      _terminal = true;
      _message = message;
    });
  }

  void _receive(dynamic message) {
    if (!mounted || message is! String || _terminal) return;
    final data = jsonDecode(message);
    if (data is! Map<String, dynamic>) return;
    switch (data['type']) {
      case 'waiting':
        setState(() => _waiting = true);
      case 'start':
        _side = data['you'] as int;
        _movementTimer?.cancel();
        _movementTimer = Timer.periodic(const Duration(milliseconds: 85), (_) => _sendMove());
        setState(() {
          _waiting = false;
          _state = data;
        });
      case 'frame':
        setState(() => _state = data);
      case 'finished':
        _movementTimer?.cancel();
        _movement = Offset.zero;
        _terminal = true;
        final result = data['result'];
        final winner = result is Map ? result['winner'] : null;
        setState(() {
          _waiting = false;
          if (data['fighters'] != null) _state = data;
          _showPrison = data['custody'] is Map;
          _message = switch (data['reason']) {
            'capture' => winner == _side ? 'وصلت بالملك الأسير إلى السجن.' : 'وصلت المرافقة إلى السجن.',
            'custody_failed' => 'تعذّر تسجيل الأسر. حاول مرة أخرى.',
            'no_opponent' => 'لم يصل ملك منافس إلى القافلة بعد.',
            'no_escort' => 'لا توجد مرافقة لملك من قبيلتك أو أصدقائك الآن.',
            'timeout' => 'انتهى وقت المبارزة بالتعادل.',
            _ => 'انتهت المبارزة بعد مغادرة أحد اللاعبين.',
          };
        });
    }
  }

  void _send(Map<String, Object> input) {
    if (_channel == null || _waiting || _terminal || _side == null) return;
    _channel!.sink.add(jsonEncode(input));
  }

  void _sendMove() => _send({'kind': 'move', 'x': _movement.dx, 'y': _movement.dy});

  void _steer(Offset local, Size area) {
    final offset = (local - area.center(Offset.zero)) / (area.width * .3);
    final strength = math.max(1.0, offset.distance);
    setState(() => _movement = offset / strength);
  }

  void _stopSteering() {
    setState(() => _movement = Offset.zero);
    _sendMove();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFF20170C),
      appBar: AppBar(title: const Text('مبارزة القافلة')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(14),
          shrinkWrap: true,
          children: [
            if (_state case final state?) ...[
              _health(state),
              const SizedBox(height: 8),
              _arena(state),
              if (state['escort'] case final Map escort when !_terminal)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_escortInstruction(escort), textAlign: TextAlign.center),
                ),
              const SizedBox(height: 14),
            ],
            if (_waiting)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('بانتظار ملك من قبيلة أخرى عند القافلة…', textAlign: TextAlign.center),
              ),
            if (_message case final message?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(message, textAlign: TextAlign.center,
                  style: const TextStyle(color: _gold, fontSize: 18)),
              ),
            if (_showPrison)
              Center(child: FilledButton(
                onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(
                  builder: (_) => const ConvoyPrisonScreen(),
                )),
                child: const Text('السجن والفدية'),
              )),
            if (_terminal && !_showPrison)
              Center(child: FilledButton(onPressed: _retry, child: const Text('العودة إلى القافلة'))),
            if (!_terminal && !_waiting && _side != null && !_isCaptive)
              _controls(),
          ],
        ),
      ))),
    ),
  );

  Future<void> _retry() async {
    await _messages?.cancel();
    await _channel?.sink.close();
    if (!mounted) return;
    _channel = null;
    await _connect();
  }

  bool get _isCaptive {
    final escort = _state?['escort'];
    return escort is Map && escort['captive'] == _side;
  }

  String _escortInstruction(Map escort) {
    if (escort['captive'] == _side) return 'أُسرت. يستطيع أفراد قبيلتك وأصدقاؤك نصب كمين من قافلة الطريق.';
    if (escort['captor'] == _side) {
      return escort['reversed'] == true
          ? 'تحرّر الملك. قد الأسير إلى البوابة اليسرى.'
          : 'قد الأسير إلى البوابة اليمنى قبل انتهاء الوقت.';
    }
    if (escort['rescuer'] == _side) return 'اعترض الملك الآسر لتحرير الملك.';
    return 'تحررت بعد نجاح الكمين.';
  }

  Widget _health(Map<String, dynamic> state) {
    final fighters = state['fighters'] as List;
    final side = _side ?? 0;
    final escort = state['escort'];
    final opponent = escort is Map
        ? (escort['captor'] == side
            ? (escort['rescuer'] ?? escort['captive'])
            : escort['captor']) as int
        : 1 - side;
    final seconds = ((state['remaining'] as num) / 1000).ceil();
    return Row(
      children: [
        Expanded(child: _bar('ملكك', fighters[side]['hp'] as int, const Color(0xFF5A9CE5))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('$seconds ث', style: const TextStyle(color: _gold)),
        ),
        Expanded(child: _bar('الخصم', fighters[opponent]['hp'] as int, const Color(0xFFDD684B))),
      ],
    );
  }

  Widget _bar(String name, int hp, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$name · $hp%', style: const TextStyle(color: _gold)),
      const SizedBox(height: 4),
      LinearProgressIndicator(value: hp / 100, color: color, backgroundColor: const Color(0xFF433421)),
    ],
  );

  Widget _arena(Map<String, dynamic> state) => AspectRatio(
    aspectRatio: 2,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: LayoutBuilder(builder: (context, bounds) {
        final fighters = state['fighters'] as List;
        final projectiles = state['projectiles'] as List;
        final escort = state['escort'];
        final gateOnLeft = escort is Map && escort['reversed'] == true;
        return Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF8E7151), Color(0xFFE1B978), Color(0xFFD2A26D)],
            ))),
            Positioned(
              top: bounds.maxHeight * .18,
              left: gateOnLeft ? 0 : bounds.maxWidth * .78,
              width: bounds.maxWidth * .22,
              height: bounds.maxHeight * .42,
              child: Image.asset(_gate, fit: BoxFit.contain),
            ),
            Positioned(bottom: 8, left: bounds.maxWidth * .04, width: bounds.maxWidth * .24,
              height: bounds.maxHeight * .31, child: Image.asset(_wagon, fit: BoxFit.contain)),
            for (var i = 0; i < fighters.length; i++)
              _rider(fighters[i] as Map, i, bounds.biggest, escort is Map && escort['captive'] == i),
            for (final projectile in projectiles)
              _projectile(projectile as Map, bounds.biggest),
          ],
        );
      }),
    ),
  );

  Widget _projectile(Map data, Size size) {
    final x = (data['x'] as num) / 1000 * size.width;
    final y = (data['y'] as num) / 420 * size.height;
    final angle = math.atan2((data['dy'] as num).toDouble(), (data['dx'] as num).toDouble());
    return Positioned(
      left: x - 10,
      top: y - 7,
      child: Transform.rotate(
        angle: angle,
        child: Icon(data['type'] == 'chain' ? Icons.link : Icons.east,
          color: const Color(0xFFFFF3D3), size: 20),
      ),
    );
  }

  Widget _rider(Map data, int side, Size size, bool captive) {
    final mounted = data['mounted'] == true && !captive;
    final extent = size.width * (mounted ? .27 : .20);
    final blue = side == 0;
    final art = mounted ? (blue ? _blueKing : _redKing) : (blue ? _blueFoot : _redFoot);
    final x = (data['x'] as num) / 1000 * size.width;
    final y = (data['y'] as num) / 420 * size.height;
    final facing = (data['facing'] as num) * (blue ? 1 : -1);
    final shield = data['shield'] == true;
    final striking = data['effect'] != null;
    return AnimatedPositioned(
      key: ValueKey(side),
      duration: const Duration(milliseconds: 80),
      left: x - extent * .5,
      top: y - extent * .78,
      width: extent,
      height: extent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (shield)
            DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF9AE7FF), width: 2),
              color: const Color(0x337FE1FA))),
          Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(facing.toDouble(), 1, 1),
            child: Transform.rotate(
              angle: data['fallen'] == true ? 1.1 : 0,
              child: Image.asset(art, fit: BoxFit.contain),
            ),
          ),
          if (captive)
            const Align(alignment: Alignment.center, child: Icon(Icons.link, color: _gold)),
          if (striking)
            Align(alignment: data['facing'] == 1 ? Alignment.centerRight : Alignment.centerLeft,
              child: Icon(Icons.flash_on_rounded, color: _gold, size: extent * .28)),
        ],
      ),
    );
  }

  Widget _controls() => Row(
    textDirection: TextDirection.ltr,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      SizedBox.square(dimension: 104, child: LayoutBuilder(builder: (_, bounds) =>
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (event) => _steer(event.localPosition, bounds.biggest),
          onPanUpdate: (event) => _steer(event.localPosition, bounds.biggest),
          onTapUp: (_) => _stopSteering(),
          onPanEnd: (_) => _stopSteering(),
          onPanCancel: _stopSteering,
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF42311F),
              border: Border.all(color: _gold)),
            child: Center(child: Transform.translate(
              offset: _movement * 25,
              child: const CircleAvatar(radius: 17, backgroundColor: _gold),
            )),
          ),
        ),
      )),
      const SizedBox(width: 9),
      Expanded(child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 5,
        runSpacing: 3,
        children: [
          FilledButton(onPressed: () => _send({'kind': 'sword'}), child: const Text('السيف')),
          OutlinedButton(onPressed: () => _send({'kind': 'special'}), child: const Text('مهارة')),
          OutlinedButton(onPressed: () => _send({'kind': 'shield'}), child: const Text('درع')),
          OutlinedButton(onPressed: () => _send({'kind': 'arrow'}), child: const Text('سهم')),
          OutlinedButton(onPressed: () => _send({'kind': 'chain'}), child: const Text('سلسلة')),
        ],
      )),
    ],
  );
}
