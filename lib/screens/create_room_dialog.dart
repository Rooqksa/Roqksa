// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/room_service.dart';

Future<({String id, String name, int seatCount})?> showCreateRoomDialog(
  BuildContext context,
) async {
  final nameController = TextEditingController();
  final descriptionController = TextEditingController();
  var category = 'عام';
  var isPrivate = false;
  var micMode = 'approval';
  var seatCount = 12;
  var saving = false;

  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<({String id, String name, int seatCount})>(
    context: context,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إنشاء غرفة جديدة'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'اسم الغرفة',
                      hintText: 'مثال: مجلس الأصدقاء',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: descriptionController,
                    maxLength: 160,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'وصف الغرفة'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'التصنيف'),
                    items: const ['عام', 'تعـارف', 'مجالس', 'هدوء', 'ألعاب']
                        .map((value) => DropdownMenuItem(value: value, child: Text(value)))
                        .toList(),
                    onChanged: saving ? null : (value) {
                      if (value != null) setDialogState(() => category = value);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('غرفة خاصة'),
                    subtitle: const Text('تظهر في قائمة غرفك الخاصة فقط حالياً.'),
                    value: isPrivate,
                    onChanged: saving ? null : (value) => setDialogState(() => isPrivate = value),
                  ),
                  DropdownButtonFormField<String>(
                    value: micMode,
                    decoration: const InputDecoration(labelText: 'نظام المايك'),
                    items: const [
                      DropdownMenuItem(value: 'approval', child: Text('طلب مقعد — بموافقة المضيف')),
                      DropdownMenuItem(value: 'open', child: Text('مفتوح للجميع')),
                    ],
                    onChanged: saving ? null : (value) {
                      if (value != null) setDialogState(() => micMode = value);
                    },
                  ),
                  DropdownButtonFormField<int>(
                    value: seatCount,
                    decoration: const InputDecoration(labelText: 'عدد المقاعد'),
                    items: const [8, 10, 12, 14, 16, 20, 24]
                        .map((value) => DropdownMenuItem(value: value, child: Text('$value مقعد')))
                        .toList(),
                    onChanged: saving ? null : (value) {
                      if (value != null) setDialogState(() => seatCount = value);
                    },
                  ),
                  if (isPrivate)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'ملاحظة: الغرفة الخاصة محصورة بمالكها في هذه المرحلة؛ دعوات الأعضاء وكلمة المرور ستضاف بعد تجهيز تحقق آمن.',
                        style: TextStyle(fontSize: 12, color: Colors.orangeAccent),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: saving ? null : () async {
                if (saving) return;
                setDialogState(() => saving = true);
                try {
                  final roomId = await RoomService().createRoom(
                    name: nameController.text,
                    description: descriptionController.text,
                    category: category,
                    isPrivate: isPrivate,
                    micMode: micMode,
                    seatCount: seatCount,
                  );
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext, (
                    id: roomId,
                    name: nameController.text.trim(),
                    seatCount: seatCount,
                  ));
                } catch (error) {
                  if (!dialogContext.mounted) return;
                  setDialogState(() => saving = false);
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text('تعذر إنشاء الغرفة: $error')),
                  );
                }
              },
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('إنشاء الغرفة'),
            ),
          ],
        ),
      ),
    ),
  );
  final result = await navigator.push(route);
  await route.completed;
  nameController.dispose();
  descriptionController.dispose();
  return result;
}
