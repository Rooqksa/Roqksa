// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../widgets/burgundy_theme.dart';

const _gold = Color(0xFFF2CB85);
const _coin = 'assets/games/farm-coin.webp';
const _amounts = [10, 500, 6000, 30000, 100000];
const _options = {
  'lion': ('الأسد', '🦁'),
  'tomato': ('الطماط', '🍅'),
  'gazelle': ('الغزالة', '🦌'),
  'pepper': ('الفلفل', '🫑'),
  'shark': ('القرش', '🦈'),
  'carrot': ('الجزر', '🥕'),
  'rabbit': ('الأرنب', '🐇'),
  'corn': ('الذرة', '🌽'),
};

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
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  Map<String, dynamic>? _state;
  Map<String, dynamic>? _pending;
  String? _choice;
  String? _result;
  String? _message;
  int _amount = 10;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _busy = true);
    try {
      final data = await _request('state');
      if (mounted)
        setState(() {
          _state = data;
          _message = null;
        });
    } on _WheelError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر تحميل اللعبة. حاول مجددًا.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _spin() async {
    final random = Random.secure();
    _pending ??= {
      'choice': _choice,
      'amount': _amount,
      'revision': _state?['revision'],
      'requestId': List.generate(
        24,
        (_) => random.nextInt(16).toRadixString(16),
      ).join(),
    };
    setState(() {
      _busy = true;
      _message = null;
      _result = null;
    });
    try {
      final data = await _request('spin', _pending!);
      if (!mounted) return;
      await _animation.forward(from: 0).orCancel;
      if (!mounted) return;
      final result = data['result'] as String;
      final won = data['won'] as int;
      setState(() {
        _state = data;
        _result = result;
        _pending = null;
        _message = won > 0
            ? '${_options[result]?.$1} · ربحت $won نقطة'
            : '${_options[result]?.$1} · جرّب مرة ثانية';
      });
    } on _WheelError catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = null;
        _message = error.message;
      });
    } catch (_) {
      if (mounted)
        setState(() => _message = 'تعذر استلام النتيجة. اضغط لإعادة المحاولة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final history = (state?['history'] as List? ?? const [])
        .whereType<String>();
    final enabled = state?['enabled'] == true;
    final canSpin =
        enabled &&
        _choice != null &&
        !_busy &&
        (state?['balance'] as int? ?? 0) >= _amount;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BurgundyTheme.background,
        appBar: AppBar(
          title: const Text('عجلة المزرعة'),
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: _busy || _pending != null ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (state != null) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Image.asset(_coin, width: 44),
                      title: Text('${state['balance']} نقطة'),
                      subtitle: Text(
                        'نقاط لعب مجانية • فرصة كل خيار ١ من ٨ • المكافأة ×${state['multiplier']}',
                      ),
                    ),
                    if (!enabled) const Text('اللعبة متوقفة مؤقتًا.'),
                  ],
                  if (state == null && _busy) const LinearProgressIndicator(),
                  AspectRatio(
                    aspectRatio: 1,
                    child: AnimatedBuilder(
                      animation: _animation,
                      builder: (context, _) => LayoutBuilder(
                        builder: (context, constraints) {
                          final size = constraints.maxWidth;
                          final keys = _options.keys.toList();
                          final animatedIndex =
                              (_animation.value * 24).floor() % keys.length;
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: size * .80,
                                height: size * .80,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: BurgundyTheme.panel,
                                  border: Border.all(color: _gold, width: 2),
                                ),
                                alignment: Alignment.center,
                                child: Image.asset(_coin, width: size * .26),
                              ),
                              for (var i = 0; i < keys.length; i++)
                                Positioned(
                                  left: size * (.385 + .365 * sin(i * pi / 4)),
                                  top: size * (.385 - .365 * cos(i * pi / 4)),
                                  width: size * .23,
                                  height: size * .23,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      shape: const CircleBorder(),
                                      foregroundColor: BurgundyTheme.ink,
                                      disabledForegroundColor:
                                          BurgundyTheme.ink,
                                      backgroundColor:
                                          _result == keys[i] ||
                                              (_animation.isAnimating &&
                                                  animatedIndex == i)
                                          ? const Color(0xFF82601E)
                                          : _choice == keys[i]
                                          ? const Color(0xFF175543)
                                          : BurgundyTheme.panel,
                                      side: const BorderSide(color: _gold),
                                    ),
                                    onPressed:
                                        enabled && !_busy && _pending == null
                                        ? () =>
                                              setState(() => _choice = keys[i])
                                        : null,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _options[keys[i]]!.$2,
                                          style: TextStyle(
                                            fontSize: size * .08,
                                          ),
                                        ),
                                        Text(
                                          _options[keys[i]]!.$1,
                                          maxLines: 1,
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final value in _amounts)
                        ChoiceChip(
                          selected: value == _amount,
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(_coin, width: 30),
                              Text('$value'),
                            ],
                          ),
                          onSelected: enabled && !_busy && _pending == null
                              ? (_) => setState(() => _amount = value)
                              : null,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: canSpin || (!_busy && _pending != null)
                        ? _spin
                        : null,
                    child: Text(
                      _busy && state != null
                          ? 'لحظة…'
                          : _pending != null
                          ? 'إعادة المحاولة'
                          : 'لف العجلة',
                    ),
                  ),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(_message!, textAlign: TextAlign.center),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'آخر النتائج',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 7),
                  if (history.isEmpty)
                    const Text('تظهر النتائج هنا بعد أول لفة.'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (index, key) in history.indexed)
                        if (_options[key] case final option?)
                          Tooltip(
                            message: option.$1,
                            child: CircleAvatar(
                              backgroundColor: index == 0
                                  ? _gold
                                  : BurgundyTheme.panel,
                              child: Text(
                                option.$2,
                                style: const TextStyle(fontSize: 20),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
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
  Map<String, dynamic>? _data;
  String? _message;
  bool _busy = false;
  bool _enabled = true;
  int _multiplier = 3;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh({bool save = false}) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (save) {
        await _request('settings', {
          'enabled': _enabled,
          'multiplier': _multiplier,
          'revision': _data?['revision'],
        });
      }
      final data = await _request('admin');
      if (mounted)
        setState(() {
          _data = data;
          _enabled = data['enabled'] as bool;
          _multiplier = data['multiplier'] as int;
          _message = save ? 'حُفظت الإعدادات.' : null;
        });
    } on _WheelError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر الاتصال بلوحة العجلة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
            if (data != null) ...[
              SwitchListTile(
                title: const Text('تشغيل العجلة'),
                value: _enabled,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _enabled = value),
              ),
              ListTile(
                title: const Text('مضاعف مكافأة النقاط'),
                subtitle: const Text('يظهر للاعبين ويطبّق على اللفات الجديدة.'),
                trailing: DropdownButton<int>(
                  value: _multiplier,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _multiplier = value!),
                  items: [
                    for (var i = 1; i <= 5; i++)
                      DropdownMenuItem(value: i, child: Text('×$i')),
                  ],
                ),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _refresh(save: true),
                child: const Text('حفظ الإعدادات'),
              ),
              const SizedBox(height: 16),
              Text(
                'الأكثر اختيارًا',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final item in data['totals'] as List)
                ListTile(
                  leading: Text(_options[item['choice']]?.$2 ?? ''),
                  title: Text(_options[item['choice']]?.$1 ?? ''),
                  trailing: Text('${item['picks']} اختيار'),
                ),
            ],
            if (_message != null) Text(_message!),
          ],
        ),
      ),
    );
  }
}
