// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/app_palette_service.dart';
import 'roqksa_palette.dart';

class AppPaletteControl extends StatefulWidget {
  const AppPaletteControl({super.key});

  @override
  State<AppPaletteControl> createState() => _AppPaletteControlState();
}

class _AppPaletteControlState extends State<AppPaletteControl> {
  bool _saving = false;

  Future<void> _select() async {
    final current = RoqksaPalette.of(context);
    final choice = await showModalBottomSheet<RoqksaPalette>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('لون البرنامج')),
              for (final palette in RoqksaPalette.values)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: palette.panel,
                    child: Icon(Icons.palette_outlined, color: palette.accent),
                  ),
                  title: Text(palette.label),
                  trailing: palette == current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(sheet, palette),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == current || _saving) return;
    setState(() => _saving = true);
    try {
      await const AppPaletteService().setPalette(choice);
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم حفظ لون البرنامج.')));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر حفظ اللون. تحقق من صلاحية المالك والاتصال.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.palette_outlined),
    title: const Text('لون البرنامج'),
    subtitle: Text('${RoqksaPalette.of(context).label} · يظهر لجميع الأعضاء'),
    trailing: const Icon(Icons.chevron_left),
    onTap: _saving ? null : _select,
  );
}
