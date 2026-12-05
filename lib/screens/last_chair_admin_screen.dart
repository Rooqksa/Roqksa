// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/last_chair_service.dart';
import '../services/room_service.dart';

class LastChairAdminScreen extends StatefulWidget {
  const LastChairAdminScreen({super.key});

  @override
  State<LastChairAdminScreen> createState() => _LastChairAdminScreenState();
}

class _LastChairAdminScreenState extends State<LastChairAdminScreen> {
  final _service = LastChairService('');
  late final _settings = _service.global.snapshots();
  late final _assigned = _service.assignments.snapshots();
  late final _rooms = _service.publicRooms();
  final _search = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _save(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حفظ إعداد الكرسي الأخير.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _assignById() async {
    final form = GlobalKey<FormState>();
    var id = '';
    final selected = await showDialog<String>(
      context: context,
      builder: (dialog) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تفعيل روم بالمعرّف'),
          content: Form(
            key: form,
            child: TextFormField(
              autofocus: true,
              onChanged: (value) => id = value.trim(),
              decoration: const InputDecoration(labelText: 'معرّف الروم'),
              validator: (_) => RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)
                  ? null
                  : 'أدخل معرّف روم صالحًا',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(dialog, id);
              },
              child: const Text('تفعيل'),
            ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) {
      await _save(() async {
        final roomId = RoomService.isRoomNumber(selected)
            ? await RoomService().resolveRoomNumber(selected)
            : selected;
        if (roomId == null) throw StateError('معرّف الروم غير موجود');
        await LastChairService(roomId).assign(true, selected);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('إدارة الكرسي الأخير')),
      body: Column(
        children: [
          StreamBuilder<DocumentSnapshot<ChairData>>(
            stream: _settings,
            builder: (context, snapshot) => SwitchListTile(
              title: const Text('إظهار الكرسي الأخير'),
              subtitle: const Text('تظهر اللعبة في الرومات المفعّلة فقط'),
              value: snapshot.data?.data()?['enabled'] == true,
              onChanged: _saving || !snapshot.hasData
                  ? null
                  : (enabled) => _save(() => _service.setGlobal(enabled)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'ابحث باسم الروم أو معرّفه',
              ),
            ),
          ),
          TextButton.icon(
            onPressed: _saving ? null : _assignById,
            icon: const Icon(Icons.add),
            label: const Text('تفعيل روم بالمعرّف'),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<ChairData>>(
              stream: _assigned,
              builder: (context, assignments) =>
                  StreamBuilder<QuerySnapshot<ChairData>>(
                    stream: _rooms,
                    builder: (context, rooms) => _roomList(assignments, rooms),
                  ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _roomList(
    AsyncSnapshot<QuerySnapshot<ChairData>> assignments,
    AsyncSnapshot<QuerySnapshot<ChairData>> rooms,
  ) {
    if (assignments.hasError || rooms.hasError) {
      return const Center(child: Text('تعذر تحميل الرومات.'));
    }
    if (!assignments.hasData || !rooms.hasData) {
      return const Center(child: CircularProgressIndicator());
    }
    final assigned = {
      for (final doc in assignments.data!.docs) doc.id: doc.data(),
    };
    final names = <String, String>{
      for (final entry in assigned.entries)
        if (entry.value['enabled'] == true)
          entry.key: entry.value['name'] as String,
      for (final doc in rooms.data!.docs)
        if (doc.data()['active'] == true)
          doc.id: doc.data()['title'] as String? ?? doc.id,
    };
    final term = _search.text.trim().toLowerCase();
    final ids =
        names.keys
            .where(
              (id) =>
                  id.toLowerCase().contains(term) ||
                  names[id]!.toLowerCase().contains(term),
            )
            .toList()
          ..sort((a, b) {
            final first = assigned[a]?['enabled'] == true;
            final second = assigned[b]?['enabled'] == true;
            return first == second
                ? names[a]!.compareTo(names[b]!)
                : (first ? -1 : 1);
          });
    if (ids.isEmpty) {
      return const Center(child: Text('لا توجد رومات مطابقة.'));
    }
    return ListView.builder(
      itemCount: ids.length,
      itemBuilder: (context, index) {
        final id = ids[index];
        final name = names[id]!;
        return SwitchListTile(
          title: Text(name),
          value: assigned[id]?['enabled'] == true,
          onChanged: _saving
              ? null
              : (enabled) =>
                    _save(() => LastChairService(id).assign(enabled, name)),
        );
      },
    );
  }
}

class LastChairRoomSetting extends StatefulWidget {
  const LastChairRoomSetting({
    super.key,
    required this.service,
    required this.name,
  });

  final LastChairService service;
  final String name;

  @override
  State<LastChairRoomSetting> createState() => _LastChairRoomSettingState();
}

class _LastChairRoomSettingState extends State<LastChairRoomSetting> {
  late final _setting = widget.service.assignment.snapshots();
  bool _saving = false;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<ChairData>>(
        stream: _setting,
        builder: (context, snapshot) => SwitchListTile(
          title: const Text('تفعيل الكرسي الأخير في هذا الروم'),
          value: snapshot.data?.data()?['enabled'] == true,
          onChanged: _saving || !snapshot.hasData
              ? null
              : (enabled) async {
                  setState(() => _saving = true);
                  try {
                    await widget.service.assign(enabled, widget.name);
                  } catch (_) {
                    if (mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تعذر تحديث اللعبة في هذا الروم.'),
                        ),
                      );
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
        ),
      );
}
