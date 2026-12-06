// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

typedef RoomSeatAction = ({IconData icon, String label, VoidCallback run});

Future<void> showRoomSeatActions(
  BuildContext context, {
  required String title,
  required List<RoomSeatAction> actions,
}) async {
  final action = await showModalBottomSheet<RoomSeatAction>(
    context: context,
    backgroundColor: const Color(0xFF111C2C),
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (sheet) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(title,
                style: const TextStyle(
                  color: Color(0xFFEDF4FF),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final action in actions)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: Icon(action.icon,
                  color: action.icon == Icons.logout_rounded
                      ? const Color(0xFFFF9598) : const Color(0xFF8ED7FF)),
                title: Text(action.label, style: const TextStyle(color: Color(0xFFEDF4FF))),
                onTap: () => Navigator.pop(sheet, action),
              ),
            const Divider(color: Color(0xFF2A3951)),
            TextButton(
              onPressed: () => Navigator.pop(sheet),
              child: const Text('إلغاء', style: TextStyle(color: Color(0xFF9BB4D7))),
            ),
          ],
        ),
      ),
    ),
  );
  if (context.mounted) action?.run();
}
