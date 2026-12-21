// ignore_for_file: deprecated_member_use

import '../widgets/page_colors.dart';
import 'package:flutter/material.dart';

import '../services/coin_agency_service.dart';
import '../services/friends_service.dart';

const _navy = Color(0xFF111823);
const _panel = Color(0xFF202B39);
const _gold = Color(0xFFD4A34E);
const _text = Color(0xFFF2F3F4);
const _muted = Color(0xFFB2BAC5);

const _packs = [
  (id: 'elite', name: 'باقة النخبة', coins: 1000000, price: 2750),
  (id: 'growth', name: 'باقة النمو', coins: 500000, price: 1450),
  (id: 'starter', name: 'باقة البداية', coins: 100000, price: 320),
];

String _number(int value) => value.toString().replaceAllMapped(
  RegExp(r'\d(?=(\d{3})+$)'), (match) => '${match[0]},',
);

String _digits(String input) {
  var value = input.trim();
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < 10; i++) {
    value = value.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
  }
  return value;
}

String _packName(String id) =>
    _packs.where((pack) => pack.id == id).firstOrNull?.name ?? 'باقة وكالة';

String _statusName(String status) => switch (status) {
  'pending' => 'بانتظار المراجعة',
  'approved' => 'مكتملة',
  'rejected' => 'مرفوضة',
  _ => 'قيد المراجعة',
};

class AgencyAccountEntry extends StatefulWidget {
  const AgencyAccountEntry({super.key, required this.uid});

  final String uid;

  @override
  State<AgencyAccountEntry> createState() => _AgencyAccountEntryState();
}

class _AgencyAccountEntryState extends State<AgencyAccountEntry> {
  late final _agency = const CoinAgencyService().watchActive(widget.uid);

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: _agency,
    builder: (context, snapshot) {
      if (snapshot.data != true) return const SizedBox.shrink();
      return ListTile(
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: const Text('لوحة وكيل شحن الكوينز'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.of(context).push<void>(
          ThemedPageRoute(page: 'CoinAgencyScreen',builder: (_) => const CoinAgencyScreen()),
        ),
      );
    },
  );
}

class CoinAgencyScreen extends StatefulWidget {
  const CoinAgencyScreen({super.key});

  @override
  State<CoinAgencyScreen> createState() => _CoinAgencyScreenState();
}

class _CoinAgencyScreenState extends State<CoinAgencyScreen> {
  final _service = const CoinAgencyService();
  final _memberId = TextEditingController();
  final _amount = TextEditingController();
  late Future<AgencySnapshot> _data = _service.dashboard();
  ({String action, String key, String id})? _pending;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _memberId.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _data = _service.dashboard());

  Future<bool> _confirm(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد')),
          ],
        ),
      ) == true;

  Future<void> _submit(String action, String key, Map<String, Object?> fields) async {
    if (_busy) return;
    final pending = _pending;
    if (pending != null && (pending.action != action || pending.key != key)) {
      setState(() => _message = 'أعد إرسال العملية المعلّقة أولاً للتحقق من نتيجتها.');
      return;
    }
    final id = _pending?.id ?? CoinAgencyService.newOperationId();
    _pending = (action: action, key: key, id: id);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _service.request(action, {'id': id, ...fields});
      if (!mounted) return;
      _pending = null;
      if (action == 'transfer') {
        _memberId.clear();
        _amount.clear();
      }
      _message = action == 'transfer' ? 'تم شحن الكوينز للعضو.' : 'أُرسل طلب الباقة للمراجعة.';
      _reload();
    } on AgencyRejected catch (error) {
      _pending = null;
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'تعذّر تأكيد النتيجة. أعد إرسال نفس العملية.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _transfer(int balance) async {
    final memberId = _digits(_memberId.text);
    final coins = int.tryParse(_digits(_amount.text));
    if (memberId.isEmpty || coins == null || coins <= 0) {
      setState(() => _message = 'أدخل الآيدي وعدد الكوينز.');
      return;
    }
    if (coins > balance && _pending == null) {
      setState(() => _message = 'رصيد الوكالة غير كافٍ.');
      return;
    }
    if (!await _confirm('تأكيد الشحن الفوري', 'تحويل ${_number(coins)} كوينز إلى الآيدي $memberId.') ||
        !mounted) return;
    await _submit('transfer', '$memberId:$coins', {'memberId': memberId, 'coins': coins});
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Theme(
      data: ThemeData(
        fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
        colorScheme: const ColorScheme.dark(primary: _gold, surface: _panel),
        scaffoldBackgroundColor: _navy,
        appBarTheme: const AppBarTheme(backgroundColor: _navy, foregroundColor: _text),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true, fillColor: _navy, border: OutlineInputBorder(),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('لوحة وكيل شحن الكوينز'),
          actions: [IconButton(onPressed: _busy ? null : _reload,
            tooltip: 'تحديث', icon: const Icon(Icons.refresh))],
        ),
        body: FutureBuilder<AgencySnapshot>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: OutlinedButton(
                onPressed: _reload, child: const Text('تعذّر تحميل الوكالة · إعادة المحاولة'),
              ));
            }
            final agency = snapshot.data;
            if (agency?.active != true) {
              return const Center(child: Text('الوكالة غير مفعّلة لهذا الحساب.'));
            }
            return _dashboard(agency!);
          },
        ),
      ),
    ),
  );

  Widget _dashboard(AgencySnapshot agency) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1130),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _box(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 10),
            child: Column(
              children: [
                const Chip(label: Text('وكيل شحن معتمد'),
                  avatar: Icon(Icons.verified_outlined, color: _gold)),
                const SizedBox(height: 10),
                Text('رصيد الوكالة الحالي: ${_number(agency.balance)} كوينز',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24, color: _gold, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _AgencyHeading('شراء باقة وكالة جديدة (بالجملة)', Icons.auto_awesome),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final pack in _packs)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _box(
                      padding: const EdgeInsets.all(7),
                      highlighted: pack.id == 'growth',
                      child: Column(
                        children: [
                          if (pack.id == 'growth')
                            const Text('الأكثر طلبًا', style: TextStyle(color: _gold, fontSize: 11))
                          else
                            const SizedBox(height: 16),
                          Text(pack.name, textAlign: TextAlign.center),
                          Text('${_number(pack.coins)} كوينز', textAlign: TextAlign.center,
                            style: const TextStyle(color: _gold, fontWeight: FontWeight.bold)),
                          Text('${_number(pack.price)} ر.س', style: const TextStyle(color: _muted)),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: _busy ? null : () async {
                              if (!await _confirm('طلب ${pack.name}',
                                  'تُضاف الكوينز بعد تأكيد المالك للشراء.') || !mounted) return;
                              await _submit('request-pack', pack.id, {'pack': pack.id});
                            },
                            child: const Text('شراء الباقة', textAlign: TextAlign.center),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          const _AgencyHeading('تحويل كوينز لمستخدم بالمعرّف (ID)', Icons.swap_horiz),
          const SizedBox(height: 12),
          _box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _memberId, enabled: !_busy, maxLength: 24,
                  decoration: const InputDecoration(labelText: 'معرّف المستخدم (ID)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _amount, enabled: !_busy, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'عدد الكوينز المراد تحويلها'),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _transfer(agency.balance),
                  icon: const Icon(Icons.monetization_on_outlined),
                  label: const Text('تأكيد الشحن الفوري'),
                ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_message case final String message)
            Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(message)),
          const SizedBox(height: 24),
          const _AgencyHeading('سجل التحويلات الأخيرة', Icons.receipt_long_outlined),
          const SizedBox(height: 8),
          _AgencyHistory(agency.operations),
        ],
      ),
    ),
  );
}

class _AgencyHistory extends StatelessWidget {
  const _AgencyHistory(this.operations);

  final List<AgencyOperation> operations;

  Widget _cell(String text, {bool header = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: header ? _muted : _text,
        fontWeight: header ? FontWeight.w700 : FontWeight.normal,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => _box(
    padding: const EdgeInsets.all(5),
    child: operations.isEmpty
        ? const Padding(
            padding: EdgeInsets.all(12),
            child: Text('ما فيه عمليات حتى الآن.'),
          )
        : Table(
            columnWidths: const {
              0: FlexColumnWidth(1.05),
              1: FlexColumnWidth(1.15),
              2: FlexColumnWidth(1.1),
              3: FlexColumnWidth(1.15),
            },
            border: const TableBorder(horizontalInside: BorderSide(color: _panel)),
            children: [
              TableRow(
                decoration: const BoxDecoration(color: _panel),
                children: [
                  for (final label in ['العملية', 'العضو / الباقة', 'الكمية', 'الحالة'])
                    _cell(label, header: true),
                ],
              ),
              for (final operation in operations)
                TableRow(
                  children: [
                    _cell(switch (operation.type) {
                      'transfer' => 'شحن عضو',
                      'pack' => 'طلب باقة',
                      _ => 'إدارة الرصيد',
                    }),
                    _cell(switch (operation.type) {
                      'transfer' => operation.memberId,
                      'pack' => _packName(operation.pack),
                      _ => 'المالك',
                    }),
                    _cell('${_number(operation.coins)} كوينز'),
                    _cell(_statusName(operation.status)),
                  ],
                ),
            ],
          ),
  );
}

Widget _box({required Widget child, EdgeInsets padding = const EdgeInsets.all(16),
    bool highlighted = false}) => Container(
  padding: padding,
  decoration: BoxDecoration(
    gradient: LinearGradient(colors: highlighted
        ? const [Color(0xFF494033), Color(0xFF262A2B)]
        : const [_panel, _navy]),
    border: Border.all(color: highlighted ? _gold : const Color(0xFF786542)),
    borderRadius: BorderRadius.circular(16),
  ),
  child: child,
);

class _AgencyHeading extends StatelessWidget {
  const _AgencyHeading(this.title, this.icon);
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: _gold),
      const SizedBox(width: 8),
      Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
    ],
  );
}

class CoinAgencyAdminScreen extends StatefulWidget {
  const CoinAgencyAdminScreen({super.key, this.initialUid, this.initialName});
  final String? initialUid;
  final String? initialName;

  @override
  State<CoinAgencyAdminScreen> createState() => _CoinAgencyAdminScreenState();
}

class _CoinAgencyAdminScreenState extends State<CoinAgencyAdminScreen> {
  final _service = const CoinAgencyService();
  final _memberId = TextEditingController();
  final _credit = TextEditingController();
  String? _uid;
  String? _name;
  AgencySnapshot? _data;
  bool _active = false;
  bool _busy = false;
  String? _message;
  ({String uid, bool active, int coins, String id})? _pending;

  @override
  void initState() {
    super.initState();
    if (widget.initialUid case final String uid) {
      _load(uid, widget.initialName ?? 'عضو همس الخليج');
    }
  }

  @override
  void dispose() {
    _memberId.dispose();
    _credit.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on AgencyRejected catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذّر إكمال العملية. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read(String uid, String name) async {
    final data = await _service.dashboard(targetUid: uid);
    if (!mounted) return;
    setState(() {
      _uid = uid;
      _name = name;
      _data = data;
      _active = data.active;
    });
  }

  Future<void> _load(String uid, String name) => _run(() => _read(uid, name));

  Future<void> _search() => _run(() async {
    if (_pending != null) throw const AgencyRejected('أعد حفظ العملية المعلّقة أولاً.');
    setState(() {
      _uid = null;
      _name = null;
      _data = null;
      _credit.clear();
    });
    final member = await FriendsService().findByMemberId(_memberId.text);
    if (!mounted) return;
    await _read(member['uid'] as String, member['displayName']?.toString() ?? 'عضو همس الخليج');
  });

  Future<void> _save() => _run(() async {
    final uid = _uid;
    final name = _name;
    if (uid == null || name == null) return;
    final entered = _digits(_credit.text);
    final credit = int.tryParse(entered.isEmpty ? '0' : entered);
    if (credit == null || credit < 0) {
      throw const AgencyRejected('أدخل عددًا صحيحًا للكوينز.');
    }
    final pending = _pending;
    if (pending != null && (pending.uid != uid || pending.coins != credit || pending.active != _active)) {
      throw const AgencyRejected('أعد محاولة نفس العملية المعلّقة.');
    }
    final id = pending?.id ?? CoinAgencyService.newOperationId();
    _pending = (uid: uid, active: _active, coins: credit, id: id);
    try {
      await _service.request('owner-save', {
        'id': id, 'targetUid': uid, 'active': _active, 'coins': credit,
      });
    } on AgencyRejected {
      _pending = null;
      rethrow;
    }
    _pending = null;
    if (!mounted) return;
    _credit.clear();
    await _read(uid, name);
    if (mounted) setState(() => _message = 'تم حفظ إعداد الوكالة.');
  });

  Future<void> _decide(AgencyOperation operation, bool approve) => _run(() async {
    final uid = _uid!;
    final name = _name!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? 'اعتماد شراء الباقة' : 'رفض طلب الباقة'),
        content: Text(approve
            ? 'أؤكد استلام قيمة الباقة وإضافة ${_number(operation.coins)} كوينز إلى وكالة $name.'
            : 'رفض طلب ${_packName(operation.pack)} لوكالة $name.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _service.request('owner-decide', {
      'targetUid': uid, 'id': operation.id, 'approve': approve,
    });
    if (mounted) await _read(uid, name);
    if (mounted) setState(() => _message = approve ? 'تم اعتماد الباقة.' : 'تم رفض الطلب.');
  });

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('إدارة وكلاء الشحن')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.initialUid == null) ...[
            TextField(
              controller: _memberId,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'معرّف العضو (ID)'),
              onSubmitted: (_) => _search(),
            ),
            FilledButton(onPressed: _busy ? null : _search, child: const Text('بحث')),
          ],
          if (_data case final AgencySnapshot data) ...[
            ListTile(
              title: Text(_name!),
              subtitle: Text('رصيد الوكالة: ${_number(data.balance)} كوينز'),
            ),
            SwitchListTile(
              title: const Text('تفعيل وكالة الشحن'),
              value: _active,
              onChanged: _busy || _pending != null ? null : (value) => setState(() => _active = value),
            ),
            TextField(
              enabled: !_busy && _pending == null,
              controller: _credit,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'إضافة رصيد الوكالة (اختياري)'),
            ),
            FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ الوكالة')),
            for (final operation in data.operations)
              ListTile(
                title: Text(_packName(operation.pack)),
                subtitle: Text('${_number(operation.coins)} كوينز · ${_number(operation.priceHalalas ~/ 100)} ر.س'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'تأكيد الشراء وإضافة الكوينز',
                      onPressed: _busy || !data.active ? null : () => _decide(operation, true),
                      icon: const Icon(Icons.check_circle_outline),
                    ),
                    IconButton(
                      tooltip: 'رفض الطلب', onPressed: _busy ? null : () => _decide(operation, false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_message case final String message)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(message)),
        ],
      ),
    ),
  );
}
