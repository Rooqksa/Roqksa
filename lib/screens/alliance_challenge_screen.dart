import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/agora_voice_service.dart';
import '../services/alliance_challenge_service.dart';
import '../services/friends_service.dart';

class AllianceVisibilityControl extends StatefulWidget {
  const AllianceVisibilityControl({super.key});

  @override
  State<AllianceVisibilityControl> createState() =>
      _AllianceVisibilityControlState();
}

class _AllianceVisibilityControlState extends State<AllianceVisibilityControl> {
  final _service = const AllianceChallengeService();
  bool? _visible;
  bool _saving = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _update();
  }

  Future<void> _update([bool? value]) async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final data = value == null
          ? await _service.call('visibility')
          : await _service.call('set-visibility', {'enabled': value});
      if (mounted) setState(() => _visible = data['enabled'] == true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _failed = true);
      if (value != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(allianceError(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SwitchListTile(
        title: const Text('إظهار تحدي الحلفاء'),
        subtitle: Text(
          _failed
              ? 'تعذر تحميل إعداد التحدي'
              : 'إتاحة التحدي لأعضاء القبائل في خريطة العالم',
        ),
        value: _visible ?? false,
        onChanged: _saving || _visible == null ? null : _update,
      ),
      if (_failed)
        TextButton(onPressed: _update, child: const Text('إعادة المحاولة')),
    ],
  );
}

enum _Unit {
  archers('الرماة', null),
  infantry('المشاة', 'infantry'),
  cavalry('الفرسان', 'horse'),
  catapults('المجانيق', 'catapult');

  const _Unit(this.label, this.asset);
  final String label;
  final String? asset;
}

class AllianceChallengeScreen extends StatefulWidget {
  const AllianceChallengeScreen({super.key, this.targetId, this.targetName});

  final String? targetId;
  final String? targetName;

  @override
  State<AllianceChallengeScreen> createState() =>
      _AllianceChallengeScreenState();
}

class _AllianceChallengeScreenState extends State<AllianceChallengeScreen> {
  final _service = const AllianceChallengeService();
  Map<String, dynamic>? _challenge;
  String? _error;
  bool _loaded = false;
  bool _enabled = false;
  bool _requesting = false;
  bool _refreshing = false;
  int _revision = 0;
  bool _voiceBusy = false;
  bool _listening = false;
  bool _speaking = false;
  bool _listenRequested = false;
  Timer? _timer;
  AgoraVoiceService? _voice;
  String? _voiceChannel;

  static const _gold = Color(0xFFF6DB9B);
  static const _deepGreen = Color(0xFF0C2720);

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 7), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    final voice = _voice;
    if (voice != null) unawaited(voice.leave().catchError((Object _) {}));
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_requesting || _refreshing) return;
    _refreshing = true;
    final revision = _revision;
    try {
      final data = await _service.call('status');
      if (revision == _revision) await _apply(data);
    } catch (error) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loaded = true;
        _error = allianceError(error);
      });
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _act(
    String action, [
    Map<String, dynamic> parameters = const {},
  ]) async {
    if (_requesting) return;
    setState(() => _requesting = true);
    _revision++;
    try {
      await _apply(
        await _service.call(action, {
          if (_challenge case {'id': final String id}) 'id': id,
          ...parameters,
        }),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(allianceError(error))));
      }
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  Future<void> _apply(Map<String, dynamic> data) async {
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _error = null;
      _enabled = data['enabled'] == true;
      _challenge = data['challenge'] as Map<String, dynamic>?;
    });
    if (_challenge?['channel'] != _voiceChannel && _listenRequested) {
      await _syncVoice();
    }
  }

  Future<void> _syncVoice() async {
    if (_voiceBusy || !mounted) return;
    setState(() => _voiceBusy = true);
    final challenge = _challenge;
    final channel = _listenRequested
        ? (challenge?['channel'] as String?)
        : null;
    try {
      if (_voiceChannel == channel) return;
      final old = _voice;
      _voice = null;
      _voiceChannel = null;
      setState(() {
        _listening = false;
        _speaking = false;
      });
      if (old != null) await old.leave();
      if (channel == null || !mounted) return;
      final voice = AgoraVoiceService(
        allianceChallengeId: challenge!['id'] as String,
      );
      _voice = voice;
      voice.preparePlayback();
      await voice.join(
        channelName: channel,
        onRemoteUserJoined: (_) {},
        onRemoteUserLeft: (_) {},
        onLocalJoin: () {},
        onConnectionStateChanged: (_) {},
        onSpeechDetected: (_, __) {},
      );
      if (!mounted) {
        await voice.leave();
        return;
      }
      _voiceChannel = channel;
      setState(() => _listening = true);
    } catch (error) {
      _listenRequested = false;
      final voice = _voice;
      _voice = null;
      if (voice != null) await voice.leave().catchError((Object _) {});
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(allianceError(error))));
      }
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  Future<void> _mic() async {
    final voice = _voice;
    final channel = _voiceChannel;
    if (voice == null || channel == null || _voiceBusy) return;
    setState(() => _voiceBusy = true);
    try {
      if (_speaking) {
        await voice.stopMicrophone();
      } else {
        await voice.startMicrophone(channel);
      }
      if (mounted) setState(() => _speaking = !_speaking);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(allianceError(error))));
      }
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  Future<void> _pickDelegate(List<String> members) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('تفويض القيادة والمايك')),
              ListTile(
                leading: const Icon(Icons.undo),
                title: const Text('استعادة القيادة'),
                onTap: () => Navigator.pop(context, ''),
              ),
              for (final uid in members)
                if (uid != FirebaseAuth.instance.currentUser?.uid)
                  _DelegateTile(uid: uid),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null) {
      await _act('delegate', {'uid': selected.isEmpty ? null : selected});
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: _deepGreen,
      appBar: AppBar(
        title: const Text('تحدي الحلفاء'),
        backgroundColor: _deepGreen,
        foregroundColor: _gold,
      ),
      body: _loaded
          ? RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: _content(),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    ),
  );

  List<Widget> _content() {
    if (_error != null && _challenge == null) {
      return [
        Center(
          child: Text(_error!, style: const TextStyle(color: _gold)),
        ),
      ];
    }
    if (!_enabled) {
      return [
        const Center(
          child: Text(
            'تحدي الحلفاء غير متاح حالياً.',
            style: TextStyle(color: _gold),
          ),
        ),
      ];
    }
    final challenge = _challenge;
    if (challenge == null) {
      return [
        Text(
          widget.targetName == null
              ? 'لا يوجد تحدٍ جارٍ. يقدر قائد الحلف يختار قلعة خصم من خريطة العالم.'
              : 'ادعُ حلف ${widget.targetName} للمشاركة بكامل جيشه.',
          style: const TextStyle(color: _gold),
        ),
        if (widget.targetId != null)
          FilledButton(
            onPressed: _requesting
                ? null
                : () => _act('invite', {'target': widget.targetId}),
            child: const Text('إرسال دعوة التحدي'),
          ),
      ];
    }
    final own = challenge['side'] as Map<String, dynamic>;
    final rival = challenge['rival'] as Map<String, dynamic>;
    final phase = challenge['phase'];
    final leader = challenge['leader'] == true;
    final command = challenge['canCommand'] == true;
    final incoming = challenge['incoming'] == true;
    return [
      Text(
        '${own['name']} ضد ${rival['name']}',
        style: const TextStyle(
          color: _gold,
          fontWeight: FontWeight.bold,
          fontSize: 23,
        ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 12),
      if (_error case final String error)
        Text(error, style: const TextStyle(color: _gold)),
      if (phase == 'waiting') ...[
        Text(
          incoming
              ? 'وصلت دعوة تحدٍ إلى حلفك.'
              : 'بانتظار رد قائد الحلف الآخر.',
          style: const TextStyle(color: _gold),
        ),
        if (leader && incoming)
          FilledButton(
            onPressed: _requesting ? null : () => _act('accept'),
            child: const Text('قبول بكامل الجيش'),
          ),
        if (leader)
          OutlinedButton(
            onPressed: _requesting ? null : () => _act('cancel'),
            child: Text(incoming ? 'رفض الدعوة' : 'إلغاء الدعوة'),
          ),
      ],
      if (phase == 'active' || phase == 'finished') ...[
        _battlefield(own, rival),
        const SizedBox(height: 12),
        if (phase == 'active') ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                onPressed: _voiceBusy
                    ? null
                    : () {
                        _listenRequested = !_listenRequested;
                        _syncVoice();
                      },
                icon: Icon(
                  _listening ? Icons.volume_off_outlined : Icons.headphones,
                ),
                label: Text(
                  _listening ? 'مغادرة صوت الحلف' : 'استماع لصوت الحلف',
                ),
              ),
              if (command && _listening)
                OutlinedButton.icon(
                  onPressed: _voiceBusy ? null : _mic,
                  icon: Icon(_speaking ? Icons.mic_off : Icons.mic),
                  label: Text(_speaking ? 'كتم المايك' : 'فتح المايك'),
                ),
              if (leader)
                OutlinedButton(
                  onPressed: _requesting
                      ? null
                      : () => _pickDelegate(
                          List<String>.from(challenge['members'] as List),
                        ),
                  child: const Text('تفويض القيادة والمايك'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (command)
            FilledButton.icon(
              onPressed: _requesting ? null : () => _act('full'),
              icon: const Icon(Icons.flag),
              label: const Text('هجوم كامل'),
            ),
          for (final unit in _Unit.values)
            if ((own['army'][unit.name] as int) > 0 &&
                !(own['sent'] as List).contains(unit.name))
              ListTile(
                textColor: _gold,
                title: Text(unit.label),
                subtitle: Text('${own['army'][unit.name]}'),
                trailing: own['order'] == unit.name
                    ? FilledButton(
                        onPressed: _requesting
                            ? null
                            : () => _act('advance', {'unit': unit.name}),
                        child: Text('هجوم ${unit.label}'),
                      )
                    : command
                    ? OutlinedButton(
                        onPressed: _requesting
                            ? null
                            : () => _act('order', {'unit': unit.name}),
                        child: const Text('إصدار أمر'),
                      )
                    : null,
              ),
          if ((own['sent'] as List).length ==
              (own['army'] as Map).values
                  .where((count) => (count as int) > 0)
                  .length)
            const Text(
              'جيشك تحرّك بالكامل. بانتظار الحلف المنافس.',
              style: TextStyle(color: _gold),
            ),
        ],
      ],
      if (phase == 'finished' || phase == 'cancelled') ...[
        Text(
          switch (challenge['outcome']) {
            'win' => 'فاز حلفك',
            'loss' => 'فشل الهجوم',
            'draw' => 'تعادل الحلفان',
            _ => 'أُغلقت الدعوة',
          },
          textAlign: TextAlign.center,
          style: const TextStyle(color: _gold, fontSize: 24),
        ),
        if (leader)
          OutlinedButton(
            onPressed: _requesting ? null : () => _act('dismiss'),
            child: const Text('إغلاق التحدي'),
          ),
      ],
    ];
  }

  Widget _battlefield(Map<String, dynamic> own, Map<String, dynamic> rival) =>
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: _gold),
          image: const DecorationImage(
            image: AssetImage('assets/tribes/world-terrain.webp'),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(Color(0x99212B1A), BlendMode.srcATop),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      own['name'] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _gold),
                    ),
                  ),
                  const Icon(Icons.shield_outlined, color: _gold),
                  Expanded(
                    child: Text(
                      rival['name'] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _gold),
                    ),
                  ),
                ],
              ),
              for (final unit in _Unit.values)
                Row(
                  children: [
                    Expanded(child: _formation(own, unit, left: false)),
                    SizedBox(
                      width: 62,
                      child: Text(
                        unit.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _gold, fontSize: 12),
                      ),
                    ),
                    Expanded(child: _formation(rival, unit, left: true)),
                  ],
                ),
            ],
          ),
        ),
      );

  Widget _formation(
    Map<String, dynamic> side,
    _Unit unit, {
    required bool left,
  }) {
    final count = side['army'][unit.name] as int;
    final moved = (side['sent'] as List).contains(unit.name);
    return SizedBox(
      height: 58,
      child: LayoutBuilder(
        builder: (context, bounds) => Stack(
          alignment: Alignment.topCenter,
          children: [
            AnimatedPositioned(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 1600),
              curve: Curves.easeInOutCubic,
              width: bounds.maxWidth * .74,
              left: bounds.maxWidth * (moved ? (left ? .26 : 0) : .13),
              top: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < count.clamp(0, 3); i++)
                    Flexible(child: _unitSprite(unit)),
                ],
              ),
            ),
            Positioned(
              bottom: 3,
              child: Text(
                '$count',
                style: const TextStyle(
                  color: _gold,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unitSprite(_Unit unit) {
    final asset = unit.asset;
    if (asset != null) {
      return Image.asset(
        'assets/tribes/world-$asset.webp',
        height: 33,
        fit: BoxFit.contain,
      );
    }
    return const SizedBox(
      width: 33,
      height: 33,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: 264,
          maxWidth: 264,
          minHeight: 627,
          maxHeight: 627,
          child: Image(
            image: AssetImage('assets/tribes/world-march-directions.webp'),
          ),
        ),
      ),
    );
  }
}

class _DelegateTile extends StatefulWidget {
  const _DelegateTile({required this.uid});

  final String uid;

  @override
  State<_DelegateTile> createState() => _DelegateTileState();
}

class _DelegateTileState extends State<_DelegateTile> {
  late final _profile = FriendsService().loadPublicProfile(widget.uid);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _profile,
    builder: (context, snapshot) => ListTile(
      leading: const Icon(Icons.person_outline),
      title: Text(snapshot.data?['displayName'] as String? ?? 'عضو همس الخليج'),
      subtitle: snapshot.data?['displayName'] == null ? Text(widget.uid) : null,
      onTap: () => Navigator.pop(context, widget.uid),
    ),
  );
}
