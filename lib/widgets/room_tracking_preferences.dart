// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/room_tracking_service.dart';

Future<void> showRoomTrackingPreferences(BuildContext context, String uid) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _RoomTrackingPreferences(uid: uid),
    );

class _RoomTrackingPreferences extends StatefulWidget {
  const _RoomTrackingPreferences({required this.uid});

  final String uid;

  @override
  State<_RoomTrackingPreferences> createState() =>
      _RoomTrackingPreferencesState();
}

class _RoomTrackingPreferencesState extends State<_RoomTrackingPreferences> {
  final _service = RoomTrackingService();
  late final _profile = _service.profile(widget.uid).snapshots();
  RoomTrackingMode? _selection;
  bool _saving = false;

  Future<void> _save(RoomTrackingMode mode) async {
    setState(() => _saving = true);
    try {
      await _service.setMode(widget.uid, mode);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذر حفظ إعداد التتبّع.')));
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: StreamBuilder(
          stream: _profile,
          builder: (context, snapshot) {
            final selected = _selection ?? _service.mode(snapshot.data?.data());
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'خصوصية تتبّع الغرف',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (snapshot.hasError)
                  const Text('تعذر تحميل إعداد التتبّع.')
                else if (!snapshot.hasData)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  for (final option in RoomTrackingMode.values.reversed)
                    Card(
                      child: ListTile(
                        enabled: !_saving,
                        selected: selected == option,
                        leading: Icon(
                          selected == option
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                        ),
                        title: Text(switch (option) {
                          RoomTrackingMode.open => 'مسموح للجميع',
                          RoomTrackingMode.request => 'بطلب إذن',
                          RoomTrackingMode.off => 'إيقاف التتبّع',
                        }),
                        subtitle: Text(switch (option) {
                          RoomTrackingMode.open =>
                            'يقدر أي عضو يتتبّع غرفك العامة بدون طلب إذن',
                          RoomTrackingMode.request =>
                            'يوصلك إشعار وتختار سماح أو رفض',
                          RoomTrackingMode.off =>
                            'تخفي نشاطك في الغرف وتسحب أذونات التتبّع',
                        }),
                        onTap: () => setState(() => _selection = option),
                      ),
                    ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _saving ? null : () => _save(selected),
                    child: Text(_saving ? 'جارٍ الحفظ' : 'حفظ'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}
