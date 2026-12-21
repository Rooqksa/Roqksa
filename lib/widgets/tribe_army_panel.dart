// ignore_for_file: deprecated_member_use

import 'page_colors.dart';
import 'package:flutter/material.dart';

import '../services/tribe_army_service.dart';
import '../screens/tribe_city_screen.dart';
import 'tribe_castle_theme.dart';

const _designNames = {
  5: 'مقاتل صحراوي',
  6: 'رامية الواحة',
  7: 'حارس جبلي',
  8: 'فارس ملكي',
};

class TribeArmyPanel extends StatelessWidget {
  const TribeArmyPanel({
    super.key,
    required this.tribeId,
    required this.isLeader,
    required this.tribeName,
    required this.canEnterCity,
    required this.snapshot,
  });

  final String tribeId;
  final String tribeName;
  final bool isLeader;
  final bool canEnterCity;
  final AsyncSnapshot<TribeArmySetup?> snapshot;

  @override
  Widget build(BuildContext context) {
    final setup = snapshot.data;
    final waiting = snapshot.connectionState == ConnectionState.waiting;
    final design = TribeCastleTheme.forCastle(setup?.castle);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (snapshot.hasError)
            const Text('تعذر تحميل تشكيل القبيلة.')
          else if (waiting)
            const LinearProgressIndicator()
          else ...[
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (setup != null && canEnterCity)
                  FilledButton.icon(
                    icon: const Icon(Icons.castle_outlined),
                    label: const Text('دخول القلعة'),
                    onPressed: () => Navigator.of(context).push<void>(
                      ThemedPageRoute(page: 'TribeCityScreen',
                        builder: (_) => TribeCityScreen(
                          tribeId: tribeId,
                          isLeader: isLeader,
                          castle: setup.castle,
                          tribeName: tribeName,
                        ),
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  icon: Icon(
                    isLeader ? Icons.tune_rounded : Icons.collections_outlined,
                  ),
                  label: Text(
                    isLeader ? 'اختيار القلعة والجيش' : 'عرض التصاميم',
                  ),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (_) => _TribeArmyPicker(
                      tribeId: tribeId,
                      canEdit: isLeader,
                      setup: setup,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (setup != null)
              Card(
                child: ExpansionTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('تشكيلة الجيش'),
                  subtitle: Text(design.label),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final id in setup.soldiers)
                          Tooltip(
                            message: _designNames[id]!,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.asset(
                                'assets/tribes/design-$id.webp',
                                width: 48,
                                height: 64,
                                fit: BoxFit.cover,
                                semanticLabel: _designNames[id],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _TribeArmyPicker extends StatefulWidget {
  const _TribeArmyPicker({
    required this.tribeId,
    required this.canEdit,
    required this.setup,
  });

  final String tribeId;
  final bool canEdit;
  final TribeArmySetup? setup;

  @override
  State<_TribeArmyPicker> createState() => _TribeArmyPickerState();
}

class _TribeArmyPickerState extends State<_TribeArmyPicker> {
  late int? _castle = widget.setup?.castle;
  late final _soldiers = {...?widget.setup?.soldiers};
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    final castle = _castle;
    if (_saving || !widget.canEdit || castle == null || _soldiers.isEmpty)
      return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await const TribeArmyService().save(
        widget.tribeId,
        TribeArmySetup(castle: castle, soldiers: _soldiers),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _saving = false;
        });
      }
    }
  }

  Widget _designs(List<int> ids, {required bool castle}) => LayoutBuilder(
    builder: (context, limits) {
      final columns = limits.maxWidth >= 600 ? 4 : 2;
      final width = (limits.maxWidth - (columns - 1) * 10) / columns;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final id in ids)
            SizedBox(
              width: width,
              child: _designButton(id, castle: castle),
            ),
        ],
      );
    },
  );

  Widget _designButton(int id, {required bool castle}) {
    final selected = castle ? _castle == id : _soldiers.contains(id);
    final color = Theme.of(context).colorScheme;
    final theme = castle ? TribeCastleTheme.forCastle(id) : null;
    final accent = theme?.accent ?? color.primary;
    return Semantics(
      selected: selected,
      child: Material(
        color:
            theme?.surface ??
            (selected ? color.primaryContainer : color.surfaceContainerHigh),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? accent : theme?.border ?? color.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: !widget.canEdit || _saving
              ? null
              : () => setState(() {
                  if (castle) {
                    _castle = id;
                  } else if (!_soldiers.remove(id)) {
                    _soldiers.add(id);
                  }
                }),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: theme != null ? 1.5 : .83,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (theme == null)
                      Image.asset(
                        'assets/tribes/design-$id.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        excludeFromSemantics: true,
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                        child: Image.asset(
                          theme.worldArt,
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                          excludeFromSemantics: true,
                        ),
                      ),
                    if (theme != null)
                      PositionedDirectional(
                        bottom: 5,
                        end: 5,
                        child: Image.asset(
                          theme.crest,
                          width: 40,
                          height: 40,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(9),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        theme?.label ?? _designNames[id]!,
                        style: theme == null
                            ? null
                            : const TextStyle(color: Color(0xFFFFF4DF)),
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_circle, size: 17, color: accent),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .78,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  Text(
                    widget.canEdit ? 'اختر قلعة واحدة' : 'القلاع',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  _designs(const [1, 2, 3, 4], castle: true),
                  const SizedBox(height: 16),
                  Text(
                    widget.canEdit
                        ? 'اختر نوعًا واحدًا أو أكثر للجيش'
                        : 'الجيش',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  _designs(const [5, 6, 7, 8], castle: false),
                ],
              ),
            ),
            if (widget.canEdit)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_failed)
                      const Text('تعذر حفظ التشكيلة. حاول مرة أخرى.'),
                    FilledButton(
                      onPressed: _saving || _castle == null || _soldiers.isEmpty
                          ? null
                          : _save,
                      child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ التشكيلة'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
