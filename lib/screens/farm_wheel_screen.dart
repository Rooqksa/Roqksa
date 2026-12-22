// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const _coin = 'assets/games/farm-coin.webp';
const _amounts = [10, 500, 6000, 30000, 100000];
const _multipliers = {
  'lion': 45,
  'tomato': 5,
  'gazelle': 15,
  'pepper': 5,
  'shark': 25,
  'carrot': 5,
  'rabbit': 10,
  'corn': 5,
};
const _options = {
  'lion': 'الأسد',
  'tomato': 'الطماط',
  'gazelle': 'الغزالة',
  'pepper': 'الفلفل',
  'shark': 'القرش',
  'carrot': 'الجزر',
  'rabbit': 'الأرنب',
  'corn': 'الذرة',
};

Widget _wheelIcon(String key) =>
    Image.asset('assets/games/farm-wheel/$key.webp', fit: BoxFit.contain);

class _WheelError implements Exception {
  const _WheelError(this.message);
  final String message;
}

Future<Map<String, dynamic>> _request(
  String action, [
  Map<String, dynamic> body = const {},
]) async {
  final auth = FirebaseAuth.instance;
  final user = auth.currentUser;
  final token = await user?.getIdToken();
  if (user == null || token == null || auth.currentUser?.uid != user.uid) {
    throw const _WheelError('سجّل الدخول أولاً.');
  }
  final response = await http
      .post(
        Uri.https('roqksa-agora.j222j2222.workers.dev', '/farm-wheel/$action'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      )
      .timeout(const Duration(seconds: 20));
  if (auth.currentUser?.uid != user.uid) {
    throw const _WheelError('تغيّر الحساب.');
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  if (response.statusCode >= 500) throw StateError('Wheel service unavailable');
  if (response.statusCode != 200) {
    throw _WheelError(data['error'] as String? ?? 'تعذر الاتصال بالعجلة.');
  }
  return data;
}

class FarmWheelScreen extends StatefulWidget {
  const FarmWheelScreen({super.key});

  @override
  State<FarmWheelScreen> createState() => _FarmWheelScreenState();
}

class _FarmWheelScreenState extends State<FarmWheelScreen>
    with WidgetsBindingObserver {
  Timer? _spinTimer;
  DateTime? _spinStarted;
  int _cabin = 0;
  bool _spinning = false;
  bool _slowing = false;
  Object? _animatedRound;

  void _stopSpin() {
    _spinTimer?.cancel();
    _spinning = false;
    _slowing = false;
  }

  void _startSpin() {
    if (_spinning || _state == null || _state?['enabled'] != true) return;
    final keys = _options.keys.toList();
    final previous = keys.indexOf(_result ?? '');
    if (previous >= 0) _cabin = previous;
    setState(() {
      _spinning = true;
      _spinStarted = DateTime.now();
      _animatedRound = _state?['id'];
    });
    _spinTimer = Timer.periodic(const Duration(milliseconds: 75), (_) {
      if (!mounted) return;
      if (DateTime.now().difference(_spinStarted!).inSeconds >= 25) {
        setState(_stopSpin);
        return;
      }
      setState(() => _cabin = (_cabin + 1) % keys.length);
    });
  }

  void _slowTo(String winner) {
    final keys = _options.keys.toList();
    final target = keys.indexOf(winner);
    if (target < 0) return;
    _spinTimer?.cancel();
    setState(() {
      _spinning = true;
      _slowing = true;
    });
    final total = 16 + (target - _cabin + keys.length) % keys.length;
    var step = 0;
    void advance() {
      if (!mounted || !_spinning) return;
      if (step == total) {
        setState(() {
          _result = winner;
          _stopSpin();
        });
        return;
      }
      setState(() => _cabin = (_cabin + 1) % keys.length);
      step++;
      final delay = (80 + pow(step / total, 3) * 240).round();
      _spinTimer = Timer(Duration(milliseconds: delay), advance);
    }
    advance();
  }
  final Set<String> _choices = {};
  Timer? _timer;
  Map<String, dynamic>? _state;
  DateTime? _deadline;
  DateTime? _nextSync;
  String? _result;
  String? _message;
  int _amount = 10;
  int _seconds = 0;
  bool _busy = false;
  bool _syncing = false;
  bool _background = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _background = state != AppLifecycleState.resumed;
    if (!_background) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _spinTimer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (_background || !mounted || ModalRoute.of(context)?.isCurrent != true)
      return;
    final now = DateTime.now();
    final ms = _deadline?.difference(now).inMilliseconds ?? 0;
    final seconds = max(0, (ms / 1000).ceil());
    if (_seconds != seconds) setState(() => _seconds = seconds);
    if (seconds == 0 && _deadline != null && _animatedRound != _state?['id']) {
      _startSpin();
    }
    if (_nextSync != null && !now.isBefore(_nextSync!)) _load();
  }

  void _accept(Map<String, dynamic> data) {
    final lastId = _state?['id'];
    final newRound = lastId != null && lastId != data['id'];
    final remaining = max(0, data['remainingMs'] as int);
    final now = DateTime.now();
    final confirmed = (data['selected'] as List).whereType<String>();
    final winner = data['previousResult'] as String?;
    if (newRound && !_spinning) _startSpin();
    setState(() {
      _state = data;
      _seconds = (remaining / 1000).ceil();
      _deadline = now.add(Duration(milliseconds: remaining));
      _nextSync = now.add(
        Duration(milliseconds: max(400, min(remaining + 160, 5000))),
      );
      if (newRound || confirmed.isNotEmpty) _choices.clear();
      _choices.addAll(confirmed);
      if (!_spinning) _result = winner;
      _message = null;
    });
    if (newRound && winner != null && _options.containsKey(winner)) {
      _slowTo(winner);
    } else if (newRound || data['enabled'] != true) {
      setState(() {
        _stopSpin();
        _result = winner;
      });
    }
  }

  Future<void> _load() async {
    if (_syncing || _busy) return;
    _syncing = true;
    try {
      final data = await _request('round-state');
      if (mounted && !_busy) _accept(data);
    } on _WheelError catch (error) {
      if (mounted) setState(() => _message = error.message);
      _nextSync = DateTime.now().add(const Duration(seconds: 10));
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر تحديث الجولة. حاول مجددًا.');
      _nextSync = DateTime.now().add(const Duration(seconds: 5));
    } finally {
      _syncing = false;
    }
  }

  Future<void> _confirm() async {
    if (_busy || _seconds <= 0 || _choices.isEmpty || _state == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await _request('round-select', {
        'id': _state!['id'],
        'choices': _choices.toList(),
        'amount': _amount,
      });
      if (mounted) _accept(data);
    } on _WheelError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted)
        setState(() => _message = 'تعذر تأكيد الاختيارات. حدّث الجولة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final history = (state?['history'] as List? ?? const [])
        .whereType<String>()
        .where(_options.containsKey)
        .take(8)
        .toList();
    final enabled = state?['enabled'] == true;
    final balance = state?['balance'] as int? ?? 0;
    final confirmed = (state?['selected'] as List? ?? const []).isNotEmpty;
    final canEdit = enabled && !_busy && !confirmed && _seconds > 0;
    final canSpin =
        canEdit && _choices.isNotEmpty && balance >= _amount * _choices.length;
    final message =
        _message ??
        (state == null || enabled ? null : 'اللعبة متوقفة مؤقتًا.') ??
        (state != null && balance < _amount
            ? balance < 10
                  ? 'تتجدد نقاط اللعب المجانية يوميًا.'
                  : 'اختر فئة تناسب رصيدك.'
            : null);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF360914),
        appBar: AppBar(
          backgroundColor: const Color(0xFF530E25),
          foregroundColor: Colors.white,
          title: const Text('عجلة المزرعة'),
          actions: [
            if (state?['monitor'] == true)
              IconButton(
                tooltip: 'إدارة عجلة المزرعة',
                icon: const Icon(Icons.monitor_heart_outlined),
                onPressed: () => Navigator.of(context).push(
                  ThemedPageRoute<void>(page: 'FarmWheelAdminScreen',
                    builder: (_) => const FarmWheelAdminScreen(),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'تحديث الرصيد والنتائج',
              onPressed: _busy ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = min(520.0, constraints.maxWidth);
              final size = min(
                width - 16,
                max(200.0, constraints.maxHeight - 236),
              );
              return Center(
                child: SizedBox(
                  width: width,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment.center,
                            radius: .76,
                            colors: [Color(0xFF741834), Color(0xFF360914)],
                          ),
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                              child: Row(
                                children: [
                                  Image.asset(_coin, width: 32, height: 32),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      state == null
                                          ? 'نقاط لعب مجانية'
                                          : '$balance نقطة',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  if (state != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xE607386B),
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: Text(
                                        confirmed
                                            ? 'تم تأكيد الاختيارات'
                                            : '${_choices.length} من ٤',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  IconButton(
                                    tooltip: 'قواعد اللعب',
                                    visualDensity: VisualDensity.compact,
                                    color: Colors.white,
                                    icon: const Icon(
                                      Icons.info_outline,
                                      size: 20,
                                    ),
                                    onPressed: () => showDialog<void>(
                                      context: context,
                                      builder: (context) => const AlertDialog(
                                        title: Text('قواعد العجلة'),
                                        content: Text(
                                          'اختر حتى أربعة رموز وفئة نقاط، ثم أكّد قبل نهاية الجولة. فرص الرموز المتاحة متساوية. HOT يعني أعلى مجموع نقاط في الجولة، والنتيجة تُسحب عشوائيًا.',
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (state == null && _busy)
                              const LinearProgressIndicator(),
                            SizedBox.square(
                              dimension: size,
                              child: _buildWheel(size, canEdit),
                            ),
                            const SizedBox(height: 9),
                          ],
                        ),
                      ),
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFFFBE0A8), Color(0xFFEDAE43)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  for (final value in _amounts)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                        ),
                                        child: _amountTile(value, canEdit),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF0A5B43),
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: const Color(
                                    0xFFC88F37,
                                  ),
                                  disabledForegroundColor: const Color(
                                    0xFF3D260B,
                                  ),
                                  minimumSize: const Size(0, 42),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                onPressed: canSpin ? _confirm : null,
                                child: Text(
                                  confirmed
                                      ? 'تم تأكيد الاختيارات'
                                      : _busy
                                      ? 'لحظة…'
                                      : 'تأكيد الاختيارات',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              if (message != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    message,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFF3D260B),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      _results(history),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWheel(double size, bool canEdit) {
    final keys = _options.keys.toList();
    final tile = size * .225;
    final radius = size * .365;
    final active = _spinning ? keys[_cabin] : _result;
    return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: size * .285,
              height: size * .44,
              decoration: BoxDecoration(
                gradient: const RadialGradient(
                  colors: [Color(0xFF147A86), Color(0xFF07383B)],
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFFFD482), width: 3),
                boxShadow: const [
                  BoxShadow(blurRadius: 12, color: Colors.black54),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(5, 5, 5, 3),
              child: Column(
                children: [
                  Text(
                    _state == null ? '—' : '${_seconds}s',
                    style: TextStyle(
                      fontSize: size * .065,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  FittedBox(
                    child: Text(
                      _spinning
                          ? (_slowing ? 'تحديد النتيجة' : 'النتيجة قادمة')
                          : _options[_result] ?? 'جولة تلقائية',
                      style: const TextStyle(
                        color: Color(0xFFFFE1A3),
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Expanded(child: _wheelIcon('kitten')),
                ],
              ),
            ),
            for (var i = 0; i < keys.length; i++)
              Positioned(
                left: (size - tile) / 2 + radius * sin(i * pi / 4),
                top: (size - tile) / 2 - radius * cos(i * pi / 4),
                width: tile,
                height: tile,
                child: _choiceTile(keys[i], active == keys[i], canEdit),
              ),
          ],
    );
  }

  Widget _choiceTile(String key, bool winning, bool canEdit) {
    final selected = _choices.contains(key);
    final available = (_state?['choices'] as List?)?.contains(key) == true;
    final hot = _state?['hot'] == key;
    final amount =
        (_state?['totals'] as List? ?? const [])
            .where((row) => row['choice'] == key)
            .map((row) => row['points'] as int)
            .firstOrNull ??
        0;
    final multiplier =
        (_state?['multipliers'] as Map?)?[key] ?? _multipliers[key];
    final value = amount >= 1000000
        ? '${(amount / 1000000).toStringAsFixed(2)}M'
        : '$amount';
    final shape = const BeveledRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(15)),
      side: BorderSide(color: Color(0xFFFFD482), width: 2),
    );
    return Opacity(
      opacity: available || _state == null ? 1 : .48,
      child: Semantics(
        label: _options[key],
        selected: selected,
        child: Material(
          color: winning
              ? const Color(0xFFAB651D)
              : selected
              ? const Color(0xFF14613F)
              : const Color(0xFFFFF0CF),
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: shape,
            onTap: canEdit && available
                ? () => setState(() {
                    if (!_choices.remove(key) && _choices.length < 4)
                      _choices.add(key);
                  })
                : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(3),
                  child: Column(
                    children: [
                      Expanded(child: _wheelIcon(key)),
                      Container(
                        width: double.infinity,
                        color: const Color(0xFF761A2B),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: FittedBox(
                          child: Text(
                            '×$multiplier  ·  $value',
                            style: const TextStyle(
                              color: Color(0xFFFFEBB1),
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const PositionedDirectional(
                    top: 5,
                    end: 5,
                    child: Icon(
                      Icons.check_circle,
                      color: Color(0xFF22995E),
                      size: 16,
                    ),
                  ),
                if (hot)
                  const PositionedDirectional(
                    top: 3,
                    start: 4,
                    child: Text(
                      'HOT',
                      style: TextStyle(
                        color: Color(0xFF8C1A21),
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _amountTile(int value, bool canEdit) {
    final chosen = value == _amount;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    return Semantics(
      selected: chosen,
      button: true,
      child: Material(
        shape: shape,
        color: chosen ? const Color(0xFF0C634D) : const Color(0xFFFFF2D3),
        child: InkWell(
          customBorder: shape,
          onTap: canEdit ? () => setState(() => _amount = value) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
            child: Column(
              children: [
                Image.asset(_coin, width: 26, height: 26),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$value',
                    style: TextStyle(
                      color: chosen ? Colors.white : const Color(0xFF44290C),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(List<String> history) {
    return Container(
      color: const Color(0xFFAC2035),
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'آخر النتائج',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          if (history.isEmpty)
            const Text(
              'تظهر النتائج هنا بعد أول لفة.',
              style: TextStyle(color: Colors.white, fontSize: 12),
            )
          else
            Row(
              children: [
                for (final (index, key) in history.indexed)
                  Expanded(
                    child: Tooltip(
                      message: _options[key]!,
                      child: Container(
                        height: 33,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFFF3D7),
                          border: Border.all(
                            color: index == 0
                                ? const Color(0xFFFFCB49)
                                : const Color(0xFFDD965E),
                            width: index == 0 ? 2.5 : 1,
                          ),
                        ),
                        child: _wheelIcon(key),
                      ),
                    ),
                  ),
                for (var i = history.length; i < 8; i++) const Spacer(),
              ],
            ),
        ],
      ),
    );
  }
}

class FarmWheelAdminScreen extends StatefulWidget {
  const FarmWheelAdminScreen({super.key});

  @override
  State<FarmWheelAdminScreen> createState() => _FarmWheelAdminScreenState();
}

class _FarmWheelAdminScreenState extends State<FarmWheelAdminScreen> {
  final _monitor = TextEditingController();
  final Set<String> _allowed = {};
  Map<String, dynamic>? _data;
  String? _message;
  bool _busy = false;
  bool _enabled = true;
  int _cap = 45;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _monitor.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool save = false}) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (save) {
        await _request('round-settings', {
          'enabled': _enabled,
          'pool': _allowed.toList(),
          'cap': _cap,
          'monitorId': _monitor.text.trim().replaceAllMapped(
            RegExp('[٠-٩]'),
            (match) => (match[0]!.codeUnitAt(0) - 0x660).toString(),
          ),
          'revision': _data?['revision'],
        });
      }
      final data = await _request('round-admin');
      if (mounted)
        setState(() {
          _data = data;
          _enabled = data['enabled'] as bool;
          _cap = data['cap'] as int;
          _allowed
            ..clear()
            ..addAll((data['pool'] as List).whereType<String>());
          _monitor.text = data['monitorId'] as String;
          _message = save ? 'حُفظت الإعدادات للجولة القادمة.' : null;
        });
    } on _WheelError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر الاتصال بلوحة العجلة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _totals(String label, List items) => ExpansionTile(
    title: Text(label),
    initiallyExpanded: true,
    children: [
      for (final item in items)
        ListTile(
          leading: SizedBox.square(
            dimension: 28,
            child: _wheelIcon(item['choice'] as String),
          ),
          title: Text(_options[item['choice']] ?? ''),
          subtitle: Text('${item['picks']} اختيار'),
          trailing: Text('${item['points']} نقطة'),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة عجلة المزرعة'),
          actions: [
            IconButton(
              tooltip: 'تحديث الإحصائيات',
              onPressed: _busy ? null : () => _refresh(),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (data?['owner'] == true) ...[
              SwitchListTile(
                title: const Text('تشغيل العجلة'),
                value: _enabled,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _enabled = value),
              ),
              const Text('الرموز المتاحة من الجولة القادمة'),
              Wrap(
                spacing: 6,
                children: [
                  for (final entry in _options.entries)
                    FilterChip(
                      label: Text(entry.value),
                      selected: _allowed.contains(entry.key),
                      onSelected: _busy
                          ? null
                          : (allowed) => setState(() {
                              if (allowed) {
                                _allowed.add(entry.key);
                              } else if (_allowed.length > 2) {
                                _allowed.remove(entry.key);
                              }
                            }),
                    ),
                ],
              ),
              ListTile(
                title: const Text('سقف المضاعف'),
                subtitle: const Text('يظهر المضاعف المطبّق على كل رمز.'),
                trailing: DropdownButton<int>(
                  value: _cap,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _cap = value!),
                  items: [
                    for (var i = 1; i <= 45; i++)
                      DropdownMenuItem(value: i, child: Text('×$i')),
                  ],
                ),
              ),
              TextField(
                controller: _monitor,
                keyboardType: TextInputType.number,
                maxLength: 8,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'أيدي مشرف المتابعة',
                  helperText: 'اتركه فارغًا لإلغاء صلاحية المشرف.',
                ),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _refresh(save: true),
                child: const Text('حفظ الإعدادات'),
              ),
            ],
            if (_message != null) Text(_message!),
            if (data != null) ...[
              _totals('الاختيارات في الجولة الحالية', data['current'] as List),
              _totals('إجمالي الجولة السابقة', data['previous'] as List),
              ExpansionTile(
                title: const Text('أعلى ٢٥ مشاركة في الجولة السابقة'),
                children: [
                  if ((data['entries'] as List).isEmpty)
                    const ListTile(title: Text('ما فيه مشاركات مسجّلة.')),
                  for (final item in data['entries'] as List)
                    ListTile(
                      title: Text(
                        'أيدي ${item['memberId']} · ${item['total']} نقطة',
                      ),
                      subtitle: Text(
                        '${(item['choices'] as List).map((key) => _options[key]).join('، ')} · ${item['amount']} لكل رمز',
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
