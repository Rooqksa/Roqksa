// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/friends_service.dart';
import '../services/vip_service.dart';
import '../widgets/burgundy_theme.dart';
import '../widgets/member_name.dart';
import '../widgets/member_name_color_picker.dart';
import '../widgets/room_member_avatar.dart';
import '../widgets/vip_color.dart';

const _vip = VipService();

class VipDecorationsScreen extends StatefulWidget {
  const VipDecorationsScreen({super.key, required this.uid});

  final String uid;

  @override
  State<VipDecorationsScreen> createState() => _VipDecorationsScreenState();
}

class _VipDecorationsScreenState extends State<VipDecorationsScreen> {
  late final _profile = _vip.watchProfile(widget.uid);
  bool _saving = false;

  Future<void> _equip(bool equipped) async {
    setState(() => _saving = true);
    try {
      await _vip.setFrame(widget.uid, equipped);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تغيير إطار VIP.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => _VipPage(
    title: 'الزينة',
    child: StreamBuilder<Map<String, dynamic>?>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('تعذّر تحميل الزينة.'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final profile = snapshot.data;
        final level = VipService.levelOf(profile);
        if (level == 0) {
          return const Center(child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('يظهر إطار VIP هنا بعد تفعيل مستواك من المالك.'),
          ));
        }
        final equipped = VipService.wearsFrame(profile);
        return VipColor(
          level: level,
          builder: (color) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: color, width: 3),
                          boxShadow: [
                            BoxShadow(color: color.withValues(alpha: .35), blurRadius: 14),
                          ],
                        ),
                        child: RoomMemberAvatar(
                          url: profile?['photoUrl'] as String?,
                          radius: 38,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('VIP $level', textDirection: TextDirection.ltr,
                          style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(equipped ? 'إطار VIP مركّب' : 'إطار VIP متاح'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _saving ? null : () => _equip(!equipped),
                        child: Text(equipped ? 'إزالة الإطار' : 'تركيب الإطار'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class VipAdminScreen extends StatefulWidget {
  const VipAdminScreen({super.key});

  @override
  State<VipAdminScreen> createState() => _VipAdminScreenState();
}

class _VipAdminScreenState extends State<VipAdminScreen> {
  final _memberId = TextEditingController();
  Map<String, dynamic>? _member;
  int _level = 0;
  int _colorLevel = 1;
  bool _busy = false;

  @override
  void dispose() {
    _memberId.dispose();
    super.dispose();
  }

  void _notice(String text) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text)),
  );

  Future<void> _lookup() async {
    if (_busy) return;
    final input = _memberId.text.trim().replaceAllMapped(
      RegExp('[٠-٩۰-۹]'),
      (match) {
        final code = match[0]!.codeUnitAt(0);
        return (code >= 0x06F0 ? code - 0x06F0 : code - 0x0660).toString();
      },
    );
    if (!RegExp(r'^[0-9]{8}$').hasMatch(input)) {
      _notice('أدخل المعرّف الرقمي للعضو من ٨ أرقام.');
      return;
    }
    setState(() {
      _busy = true;
      _member = null;
    });
    try {
      final member = await FriendsService().findByMemberId(input);
      if (!mounted) return;
      if (member['uid'] is! String || (member['uid'] as String).isEmpty) {
        _notice('تعذّر التحقق من حساب العضو.');
        return;
      }
      setState(() {
        _member = member;
        _level = VipService.levelOf(member);
      });
    } catch (_) {
      if (mounted) _notice('تعذّر العثور على العضو. راجع المعرّف والاتصال.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() operation, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await operation();
      if (mounted) _notice(success);
    } catch (_) {
      if (mounted) _notice('تعذّر الحفظ. راجع صلاحية المالك والاتصال.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseNameEffect(Map<String, dynamic> member) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => MemberNameColorPicker(
        name: member['displayName'] as String? ?? 'عضو روقكسا',
        initialColor: MemberName.assignedEffect(member) ?? '',
        isOwner: false,
        assigning: true,
      ),
    );
    if (!mounted || result == null) return;
    await _run(() async {
      await _vip.setNameEffect(member['uid'] as String, result);
      if (mounted) setState(() => _member = {...member, 'ownerNameEffect': result});
    }, result.isEmpty ? 'تمت إزالة اللون المعيّن.' : 'تم تعيين لون الاسم.');
  }

  Future<void> _chooseColor(int level, Color initial) async {
    var hsv = HSVColor.fromColor(initial);
    final result = await showDialog<Color>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final color = hsv.toColor();
          return AlertDialog(
            title: Text('لون إطار VIP $level'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: color,
                    child: const Icon(Icons.workspace_premium_outlined),
                  ),
                  const Text('درجة اللون'),
                  Slider(
                    activeColor: color,
                    value: hsv.hue,
                    max: 360,
                    onChanged: (value) => update(() => hsv = hsv.withHue(value)),
                  ),
                  const Text('التشبّع'),
                  Slider(
                    activeColor: color,
                    value: hsv.saturation,
                    onChanged: (value) => update(() => hsv = hsv.withSaturation(value)),
                  ),
                  const Text('السطوع'),
                  Slider(
                    activeColor: color,
                    value: hsv.value,
                    onChanged: (value) => update(() => hsv = hsv.withValue(value)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(context, color), child: const Text('حفظ اللون')),
            ],
          );
        },
      ),
    );
    if (mounted && result != null) {
      await _run(() => _vip.setColor(level, result.toARGB32() & 0xFFFFFF), 'تم حفظ لون إطار VIP.');
    }
  }

  @override
  Widget build(BuildContext context) => _VipPage(
    title: 'إدارة VIP وألوان الأسماء',
    child: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('VIP ولون اسم العضو', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                TextField(
                  controller: _memberId,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [LengthLimitingTextInputFormatter(8)],
                  textDirection: TextDirection.ltr,
                  onChanged: (_) {
                    if (_member != null) setState(() => _member = null);
                  },
                  onSubmitted: (_) => _lookup(),
                  decoration: const InputDecoration(labelText: 'المعرّف الرقمي للعضو'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _busy ? null : _lookup, child: const Text('بحث')),
                if (_member case final member?) ...[
                  const SizedBox(height: 8),
                  MemberName(
                    member['displayName'] as String? ?? 'عضو روقكسا',
                    appearance: MemberName.appearanceOf(member),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    key: ValueKey(member['uid']),
                    initialValue: _level,
                    decoration: const InputDecoration(labelText: 'مستوى VIP'),
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('إلغاء VIP')),
                      for (var level = 1; level <= VipService.defaultColors.length; level++)
                        DropdownMenuItem(value: level, child: Text('VIP $level')),
                    ],
                    onChanged: _busy ? null : (value) => setState(() => _level = value!),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => _vip.setLevel(member['uid'] as String, _level),
                            _level == 0 ? 'تم إلغاء VIP.' : 'تم تفعيل مستوى VIP.',
                          ),
                    child: const Text('حفظ المستوى'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _chooseNameEffect(member),
                    icon: const Icon(Icons.palette_outlined),
                    label: const Text('تعيين لون الاسم'),
                  ),
                ],
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('ألوان إطارات VIP', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: _colorLevel,
                  decoration: const InputDecoration(labelText: 'اختر مستوى الإطار'),
                  items: [
                    for (var level = 1; level <= VipService.defaultColors.length; level++)
                      DropdownMenuItem(value: level, child: Text('VIP $level')),
                  ],
                  onChanged: _busy ? null : (value) => setState(() => _colorLevel = value!),
                ),
                VipColor(
                  level: _colorLevel,
                  builder: (color) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(backgroundColor: color, radius: 14),
                    title: const Text('اختيار لون الإطار'),
                    trailing: const Icon(Icons.palette_outlined),
                    onTap: _busy ? null : () => _chooseColor(_colorLevel, color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _VipPage extends StatelessWidget {
  const _VipPage({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: BurgundyTheme.of(context),
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: child,
          ),
        ),
      ),
    ),
  );
}
