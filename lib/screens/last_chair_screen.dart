// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/last_chair_service.dart';

typedef _Settings = DocumentSnapshot<ChairData>;

class LastChairAvailability extends StatefulWidget {
  const LastChairAvailability({
    super.key,
    required this.service,
    required this.builder,
  });

  final LastChairService service;
  final Widget Function(BuildContext, String?, String?) builder;

  @override
  State<LastChairAvailability> createState() => _LastChairAvailabilityState();
}

class _LastChairAvailabilityState extends State<LastChairAvailability> {
  late final _global = widget.service.global.snapshots();
  late final _room = widget.service.assignment.snapshots();

  String? _revision(AsyncSnapshot<_Settings> snapshot) {
    final data = snapshot.data?.data();
    return !snapshot.hasError && data?['enabled'] == true
        ? (data?['revision'] as String?)
        : null;
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<_Settings>(
    stream: _global,
    builder: (context, global) {
      final revision = _revision(global);
      if (revision == null) return widget.builder(context, null, null);
      return StreamBuilder<_Settings>(
        stream: _room,
        builder: (context, room) =>
            widget.builder(context, revision, _revision(room)),
      );
    },
  );
}

class LastChairScreen extends StatelessWidget {
  const LastChairScreen({
    super.key,
    required this.service,
    required this.canHost,
    required this.openMic,
  });

  final LastChairService service;
  final bool Function() canHost;
  final Future<void> Function() openMic;

  static const gold = Color(0xFFF2CE87);
  static const wine = Color(0xFF310B16);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: wine,
      appBar: AppBar(
        title: const Text('الكرسي الأخير'),
        centerTitle: true,
        backgroundColor: wine,
        foregroundColor: gold,
      ),
      body: LastChairAvailability(
        service: service,
        builder: (context, global, room) => global == null || room == null
            ? const Center(
                child: Text(
                  'اللعبة غير متاحة في هذا الروم حالياً.',
                  style: TextStyle(color: gold),
                ),
              )
            : _ChairGame(
                key: ValueKey((global, room)),
                service: service,
                global: global,
                room: room,
                canHost: canHost,
                openMic: openMic,
              ),
      ),
    ),
  );
}

class _ChairGame extends StatefulWidget {
  const _ChairGame({
    super.key,
    required this.service,
    required this.global,
    required this.room,
    required this.canHost,
    required this.openMic,
  });

  final LastChairService service;
  final String global;
  final String room;
  final bool Function() canHost;
  final Future<void> Function() openMic;

  @override
  State<_ChairGame> createState() => _ChairGameState();
}

class _ChairGameState extends State<_ChairGame> {
  static const _gold = LastChairScreen.gold;
  static const _prompts = [
    'بع لنا جوال ما يشحن أبدًا',
    'اقنعنا إن النوم هواية تنافسية',
    'اخترع عذرًا طريفًا للتأخر عشر دقائق',
    'سوّ إعلانًا لمطعم ما يقدّم إلا الموية',
    'اوصف القهوة لشخص ما جرّبها أبدًا',
  ];
  ChairData? _game;
  bool _loading = true;
  bool _error = false;
  bool _busy = false;
  late final StreamSubscription<_Settings> _subscription;
  late final Timer _ticker;
  DateTime? _lastAdvance;

  @override
  void initState() {
    super.initState();
    _subscription = widget.service.state.snapshots().listen(
      (snapshot) {
        final data = snapshot.data();
        setState(() {
          _loading = false;
          _error = false;
          _game =
              data?['globalRevision'] == widget.global &&
                  data?['roomRevision'] == widget.room
              ? data
              : null;
        });
      },
      onError: (Object _) {
        if (mounted)
          setState(() {
            _error = true;
            _loading = false;
            _game = null;
          });
      },
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker.cancel();
    unawaited(_subscription.cancel());
    super.dispose();
  }

  int? _seconds(ChairData game) {
    final timestamp = game['startedAt'];
    final phase = game['phase'];
    if (timestamp is! Timestamp || phase == 'result') return null;
    final duration = phase == 'speaking' ? 60 : 15;
    final elapsed = DateTime.now()
        .difference(timestamp.toDate())
        .inMilliseconds;
    return (duration - elapsed ~/ 1000).clamp(0, duration);
  }

  void _tick() {
    final game = _game;
    if (game == null || game['phase'] == 'result') return;
    setState(() {});
    final now = DateTime.now();
    if (_seconds(game) != 0 ||
        _busy ||
        (_lastAdvance != null && now.difference(_lastAdvance!).inSeconds < 3)) {
      return;
    }
    _lastAdvance = now;
    unawaited(
      widget.service
          .advance(game['turn'] as String, game['phase'] as String)
          .catchError((Object _) {}),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إكمال الإجراء. جرّب مرة ثانية.')),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() async {
    final prompt = await showDialog<String>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SimpleDialog(
          title: const Text('اختر تحدي الجولة'),
          children: [
            for (final prompt in _prompts)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, prompt),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(prompt),
                ),
              ),
          ],
        ),
      ),
    );
    if (prompt == null || !mounted) return;
    await _run(
      () => widget.service.start(
        globalRevision: widget.global,
        roomRevision: widget.room,
        prompt: prompt,
      ),
    );
  }

  Widget _panel(Widget child) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFF4F1421),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFBB8C54)),
    ),
    padding: const EdgeInsets.all(14),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Center(child: CircularProgressIndicator(color: _gold));
    if (_error)
      return const Center(
        child: Text('تعذر تحميل الجولة.', style: TextStyle(color: _gold)),
      );
    final game = _game;
    final chair = game?['contestant'] as String?;
    final phase = game?['phase'];
    final uid = widget.service.uid;
    final queue = List<String>.from((game?['queue'] as List?) ?? []);
    final queued = queue.contains(uid);
    final keep = (game?['keep'] as int?) ?? 0;
    final change = (game?['change'] as int?) ?? 0;
    final seconds = game == null ? null : _seconds(game);
    final canStart =
        game == null ||
        (phase == 'result' && (keep >= change || queue.isNotEmpty));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 590),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.asset(
                    'assets/games/last-chair.webp',
                    width: double.infinity,
                    fit: BoxFit.fitWidth,
                  ),
                  if (chair != null)
                    FractionalTranslation(
                      translation: const Offset(0, -.27),
                      child: _ChairMember(
                        key: ValueKey(chair),
                        uid: chair,
                        onChair: true,
                      ),
                    ),
                ],
              ),
            ),
            if (seconds != null) ...[
              Text(
                '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _gold,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                ),
              ),
              LinearProgressIndicator(
                value: seconds / (phase == 'speaking' ? 60 : 15),
                color: _gold,
              ),
            ],
            const SizedBox(height: 14),
            if (game == null) ...[
              _panel(
                const Text(
                  'بانتظار المضيف يبدأ الجولة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _gold),
                ),
              ),
            ] else ...[
              _panel(
                Text(
                  game['prompt'] as String,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (phase == 'speaking' && chair == uid)
                FilledButton.icon(
                  onPressed: _busy ? null : () => _run(widget.openMic),
                  icon: const Icon(Icons.mic),
                  label: const Text('افتح مايك الروم'),
                ),
              if (phase == 'voting' && chair != uid)
                _panel(
                  _ChairVote(
                    key: ValueKey(game['turn']),
                    service: widget.service,
                    turn: game['turn'] as String,
                    active: !_busy && seconds != null && seconds > 0,
                    vote: (choice) => _run(
                      () => widget.service.vote(game['turn'] as String, choice),
                    ),
                  ),
                ),
              if (phase == 'voting' && chair == uid)
                _panel(
                  const Text(
                    'الجمهور يصوّت الآن',
                    style: TextStyle(color: _gold),
                  ),
                ),
              if (phase == 'result')
                _panel(
                  Text(
                    keep == change
                        ? 'تعادل التصويت. صاحب الكرسي يبقى ($keep–$change).'
                        : keep > change
                        ? 'صاحب الكرسي يبقى ($keep–$change).'
                        : 'الدور للمتحدّي التالي ($keep–$change).',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _gold),
                  ),
                ),
              const SizedBox(height: 12),
              _panel(
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'المتحدّي التالي',
                      style: TextStyle(color: _gold),
                    ),
                    if (queue.isEmpty)
                      const Text('الطابور فارغ', style: TextStyle(color: _gold))
                    else
                      Flexible(
                        child: _ChairMember(
                          key: ValueKey(queue.first),
                          uid: queue.first,
                        ),
                      ),
                  ],
                ),
              ),
              if (chair != uid)
                OutlinedButton(
                  onPressed: _busy || (!queued && queue.length >= 24)
                      ? null
                      : () => _run(() => widget.service.queue(!queued)),
                  style: OutlinedButton.styleFrom(foregroundColor: _gold),
                  child: Text(
                    queued
                        ? 'انسحب من الطابور · دورك ${queue.indexOf(uid) + 1}'
                        : 'أبي أتحدّى',
                  ),
                ),
            ],
            if (canStart && widget.canHost())
              FilledButton(
                onPressed: _busy ? null : _start,
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: LastChairScreen.wine,
                ),
                child: Text(
                  game == null ? 'ابدأ الجولة' : 'ابدأ الجولة التالية',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChairVote extends StatefulWidget {
  const _ChairVote({
    super.key,
    required this.service,
    required this.turn,
    required this.active,
    required this.vote,
  });

  final LastChairService service;
  final String turn;
  final bool active;
  final Future<void> Function(String) vote;

  @override
  State<_ChairVote> createState() => _ChairVoteState();
}

class _ChairVoteState extends State<_ChairVote> {
  late final _ballot = widget.service.state
      .collection('ballots')
      .doc('${widget.turn}_${widget.service.uid}')
      .snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder<_Settings>(
    stream: _ballot,
    builder: (context, snapshot) {
      final voted = snapshot.data?.exists == true;
      final enabled =
          widget.active && snapshot.hasData && !voted && !snapshot.hasError;
      return Column(
        children: [
          Text(
            voted ? 'تم تسجيل صوتك' : 'تصويت الجمهور',
            style: const TextStyle(
              color: LastChairScreen.gold,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: enabled ? () => widget.vote('keep') : null,
                  child: const Text('يبقى'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: enabled ? () => widget.vote('change') : null,
                  child: const Text('يتغيّر'),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _ChairMember extends StatefulWidget {
  const _ChairMember({super.key, required this.uid, this.onChair = false});

  final String uid;
  final bool onChair;

  @override
  State<_ChairMember> createState() => _ChairMemberState();
}

class _ChairMemberState extends State<_ChairMember> {
  late final _profile = FirebaseFirestore.instance
      .collection('publicProfiles')
      .doc(widget.uid)
      .get();

  @override
  Widget build(BuildContext context) => FutureBuilder<_Settings>(
    future: _profile,
    builder: (context, snapshot) {
      final data = snapshot.data?.data();
      final name = Text(
        data?['displayName'] as String? ?? 'عضو همس الخليج',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: LastChairScreen.gold,
          fontWeight: FontWeight.bold,
        ),
      );
      final photo = data?['photoUrl'] as String? ?? '';
      final avatar = CircleAvatar(
        radius: widget.onChair ? 30 : 17,
        backgroundColor: LastChairScreen.wine,
        foregroundColor: LastChairScreen.gold,
        foregroundImage: photo.isEmpty ? null : NetworkImage(photo),
        child: const Icon(Icons.person_outline),
      );
      if (widget.onChair) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: LastChairScreen.gold,
              child: avatar,
            ),
            const SizedBox(height: 4),
            name,
          ],
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          avatar,
          const SizedBox(width: 6),
          Flexible(child: name),
        ],
      );
    },
  );
}
