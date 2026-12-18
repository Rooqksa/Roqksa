// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../services/agora_voice_service.dart';
import '../services/royal_convoy_service.dart';

const royalConvoySprite = 'assets/tribes/royal-convoy-sprite.webp';

class RoyalConvoyMap extends ChangeNotifier {
  RoyalConvoyMap(this.tribeId);
  final String tribeId;
  WebSocketChannel? _connection;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retryAnnouncement;
  bool _disposed = false;
  bool connecting = false;
  bool tracking = false;
  bool choosing = false;
  bool _voiceBusy = false;
  bool microphone = false;
  AgoraVoiceService? _voice;
  String? _voiceChannel;
  String? _autoVoiceRaid;
  String? error;
  String? self;
  String? target;
  Offset? _guide;
  Map<String, dynamic>? raid;
  Map? home;
  List<Map> riders = const [];
  List<String> offers = const [];
  int now = 0;
  bool escort = false;

  bool get riding => self != null;
  bool get active => raid?['phase'] == 'protected' || raid?['phase'] == 'open';
  bool get open => raid?['phase'] == 'open';
  bool get protected => raid?['phase'] == 'protected';
  Map? get me => riders.where((rider) => rider['id'] == self).firstOrNull;

  static Offset point(Map point, double size) => Offset(
    (point['x'] as num).toDouble() * size / 1000,
    (point['y'] as num).toDouble() * size / 1000,
  );

  void start({required bool follow}) {
    tracking = follow;
    unawaited(_announcement());
    _retryAnnouncement = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!riding) unawaited(_announcement());
    });
  }

  Future<void> _announcement() async {
    try {
      final data = await royalConvoyRequest('announcement');
      if (_disposed || riding) return;
      _load(data);
    } catch (_) {}
  }

  void _refresh() {
    if (!_disposed) notifyListeners();
  }

  void _load(Map data) {
    raid = data['raid'] as Map<String, dynamic>?;
    now = data['now'] as int? ?? now;
    if (data['riders'] case final List list) riders = list.cast<Map>();
    if (data['offers'] case final List list) offers = list.cast<String>();
    if (data['home'] case final Map p) home = p;
    escort = data['escort'] == true;
    if (!open && _voice != null && !_voiceBusy) unawaited(_leaveVoice());
    if (open && riding && !_voiceBusy && _voice == null && raid?['id'] != _autoVoiceRaid) {
      _autoVoiceRaid = raid!['id'] as String;
      unawaited(_listen(_autoVoiceRaid!));
    }
    _refresh();
  }

  Future<void> mount(Offset? spawn, double size) async {
    if (connecting || riding) return;
    connecting = true;
    error = null;
    _refresh();
    try {
      final data = await royalConvoyRequest('ticket', {
        'tribeId': tribeId,
        if (spawn != null) 'x': spawn.dx * 1000 / size,
        if (spawn != null) 'y': spawn.dy * 1000 / size,
      });
      if (_disposed) return;
      final ws = WebSocketChannel.connect(Uri(
        scheme: 'wss', host: royalWorker, path: '/royal-convoy/play',
        queryParameters: {'ticket': data['ticket'] as String},
      ));
      _connection = ws;
      _subscription = ws.stream.listen((value) {
        if (_disposed || value is! String) return;
        final data = jsonDecode(value) as Map<String, dynamic>;
        switch (data['type']) {
          case 'hello':
            self = data['self'] as String;
            choosing = true;
            _refresh();
          case 'frame':
            _load(data);
          case 'error':
            error = data['message']?.toString();
            _refresh();
          case 'prison':
            error = 'أُسر ملكك. راجع السجن والفدية.';
            _refresh();
        }
      }, onDone: _disconnected, onError: (Object _) => _disconnected());
      await ws.ready.timeout(const Duration(seconds: 12));
    } on StateError catch (failure) {
      error = failure.message.toString();
    } catch (_) {
      error = 'تعذّر اتصال الفارس بالخريطة.';
    } finally {
      connecting = false;
      _refresh();
    }
  }

  void _disconnected() {
    if (_disposed) return;
    self = null;
    target = null;
    riders = const [];
    choosing = false;
    unawaited(_subscription?.cancel());
    _connection = null;
    unawaited(_leaveVoice());
    _refresh();
  }

  void _send(Map<String, Object> cmd) {
    if (riding) _connection?.sink.add(jsonEncode(cmd));
  }

  void toggleChoosing() {
    choosing = !choosing;
    _refresh();
  }

  void follow() {
    tracking = true;
    _refresh();
  }

  void rememberGuide(Offset guide) {
    _guide = guide;
  }

  void move(Offset local, double size) {
    _send({'kind': 'move', 'x': local.dx * 1000 / size, 'y': local.dy * 1000 / size});
  }

  void select(String id) {
    target = id;
    _refresh();
  }

  void action(String kind) {
    final id = target;
    if (id != null) _send({'kind': kind, 'target': id});
  }

  void support(String tribe, {required bool accept}) {
    _send({'kind': accept ? 'accept' : 'support', 'tribe': tribe});
  }

  Future<AgoraVoiceService> _joinVoice(String id) async {
    final channel = 'royal_${id.replaceAll('-', '')}';
    if (_voice case final current? when _voiceChannel == channel) return current;
    final current = AgoraVoiceService(royalConvoyId: id);
    _voice = current;
    current.preparePlayback();
    await current.join(channelName: channel, onRemoteUserJoined: (_) {},
      onRemoteUserLeft: (_) {}, onLocalJoin: () {}, onConnectionStateChanged: (_) {},
      onSpeechDetected: (_, __) {});
    _voiceChannel = channel;
    if (!open || !riding || _disposed) {
      await _leaveVoice();
      throw StateError('انتهت قناة القافلة.');
    }
    return current;
  }

  Future<void> _listen(String id) async {
    _voiceBusy = true;
    try {
      await _joinVoice(id);
    } catch (_) {
      await _leaveVoice();
    } finally {
      _voiceBusy = false;
      _refresh();
    }
  }

  Future<void> voice() async {
    if (_voiceBusy || !open || !riding) return;
    _voiceBusy = true;
    error = null;
    _refresh();
    try {
      if (_voice case final current? when microphone) {
        await current.stopMicrophone();
        microphone = false;
        return;
      }
      final id = raid!['id'] as String;
      final voice = await _joinVoice(id);
      await voice.startMicrophone(_voiceChannel!);
      microphone = true;
    } catch (_) {
      error = 'تعذّر تشغيل الصوت. تحقق من إذن المايك.';
      await _leaveVoice();
    } finally {
      _voiceBusy = false;
      _refresh();
    }
  }

  Future<void> _leaveVoice() async {
    final voice = _voice;
    _voice = null;
    _voiceChannel = null;
    microphone = false;
    if (voice != null) {
      try { await voice.leave(); } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retryAnnouncement?.cancel();
    unawaited(_subscription?.cancel());
    unawaited(_connection?.sink.close());
    unawaited(_leaveVoice());
    super.dispose();
  }

  Widget scene(double size, Offset origin) => ListenableBuilder(
    listenable: this,
    builder: (_, child) {
      final current = raid;
      final position = active && current?['position'] is Map ? point(current!['position'] as Map, size) : null;
      final start = me == null ? _guide ?? origin : point(me!, size);
      final width = (size * .135).clamp(120.0, 330.0).toDouble();
      return Stack(clipBehavior: Clip.none, children: [
        if (choosing)
          Positioned.fill(child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (event) => move(event.localPosition, size),
          )),
        if (position != null && tracking)
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _ConvoyLine(start, position)))),
        if (position != null)
          AnimatedPositioned(
            duration: Duration(milliseconds: riding ? 180 : 3400),
            left: position.dx - width / 2, top: position.dy - width * .5,
            width: width, height: width * 2 / 3,
            child: IgnorePointer(child: Stack(fit: StackFit.expand, children: [
              Image.asset(royalConvoySprite, fit: BoxFit.fill),
              Positioned(top: width * .144, left: width * .235, width: width * .395, height: width * .076,
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(current!['name'] as String,
                  textDirection: TextDirection.rtl, style: TextStyle(color: const Color(0xFFFFDD86),
                    fontWeight: FontWeight.w900, fontSize: width * .065)))),
            ])),
          ),
        for (final player in riders.where((r) => (r['hp'] as num) > 0 || r['held'] == true))
          _rider(player, size),
      ]);
    },
  );

  Widget _rider(Map player, double size) {
    final at = point(player, size);
    final own = player['id'] == self;
    final selected = player['id'] == target;
    final mounted = player['mounted'] == true && player['held'] != true;
    final extent = (size * (mounted ? .049 : .038)).clamp(44.0, 120.0).toDouble();
    final color = own || player['tribe'] == tribeId ? 'blue' : 'red';
    return AnimatedPositioned(
      key: ValueKey(player['id']),
      duration: const Duration(milliseconds: 180),
      left: at.dx - extent / 2, top: at.dy - extent * .84, width: extent, height: extent,
      child: IgnorePointer(
        ignoring: own || !choosing,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => select(player['id'] as String),
          child: Stack(fit: StackFit.expand, children: [
            if (own || selected)
              DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle,
                border: Border.all(color: own ? const Color(0xFFFFD471) : Colors.redAccent, width: 2))),
            Transform.flip(flipX: player['facing'] == -1,
              child: Image.asset('assets/tribes/convoy-${mounted ? 'mounted' : 'foot'}-$color.webp')),
            if (player['striking'] == true) const Icon(Icons.flash_on, color: Colors.amber),
            if (player['held'] == true) const Icon(Icons.link, color: Colors.amber),
          ]),
        ),
      ),
    );
  }
}

class _ConvoyLine extends CustomPainter {
  const _ConvoyLine(this.from, this.to);
  final Offset from;
  final Offset to;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(from, to, Paint()..strokeWidth = 7..color = const Color(0xBB201408));
    canvas.drawLine(from, to, Paint()..strokeWidth = 3..color = const Color(0xFFF6CE73));
  }
  @override
  bool shouldRepaint(_ConvoyLine oldDelegate) => oldDelegate.from != from || oldDelegate.to != to;
}
