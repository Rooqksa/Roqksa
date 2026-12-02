// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../services/tribe_army_service.dart';
import '../screens/tribe_city_screen.dart';

const _designNames = {
  1: 'قلعة نجدية',
  2: 'حصن جبلي',
  3: 'قلعة ساحلية',
  4: 'قلعة ملكية',
  5: 'مقاتل صحراوي',
  6: 'رامية الواحة',
  7: 'حارس جبلي',
  8: 'فارس ملكي',
};

class TribeArmyPanel extends StatefulWidget {
  const TribeArmyPanel({super.key, required this.tribeId, required this.isLeader, required this.tribeName, required this.canEnterCity});

  final String tribeId;
  final String tribeName;
  final bool isLeader;
  final bool canEnterCity;

  @override
  State<TribeArmyPanel> createState() => _TribeArmyPanelState();
}

class _TribeArmyPanelState extends State<TribeArmyPanel> {
  late final _setup = const TribeArmyService().watch(widget.tribeId);

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: StreamBuilder<TribeArmySetup?>(
        stream: _setup,
        builder: (context, snapshot) {
          final setup = snapshot.data;
          final waiting = snapshot.connectionState == ConnectionState.waiting;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('قلعة القبيلة والجيش', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              if (snapshot.hasError)
                const Text('تعذر تحميل تشكيل القبيلة.')
              else if (waiting)
                const LinearProgressIndicator()
              else ...[
                if (setup == null)
                  const Text('لم تُختر القلعة وتشكيلة الجيش بعد.')
                else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: 1.8,
                      child: Image.asset(
                        'assets/tribes/design-${setup.castle}.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        semanticLabel: _designNames[setup.castle],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(_designNames[setup.castle]!),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final id in setup.soldiers)
                        Tooltip(
                          message: _designNames[id]!,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset('assets/tribes/design-$id.webp',
                              width: 48, height: 64, fit: BoxFit.cover,
                              semanticLabel: _designNames[id]),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                if (setup != null && widget.canEnterCity)
                  FilledButton.icon(
                    icon: const Icon(Icons.castle_outlined),
                    label: const Text('ادخل المدينة داخل القلعة'),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(builder: (_) => TribeCityScreen(
                        tribeId: widget.tribeId, isLeader: widget.isLeader,
                        castle: setup.castle, tribeName: widget.tribeName,
                      )),
                    ),
                  ),
                OutlinedButton.icon(
                  icon: Icon(widget.isLeader ? Icons.tune_rounded : Icons.collections_outlined),
                  label: Text(widget.isLeader ? 'اختيار القلعة والجيش' : 'عرض التصاميم'),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (_) => _TribeArmyPicker(
                      tribeId: widget.tribeId,
                      canEdit: widget.isLeader,
                      setup: setup,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _TribeArmyPicker extends StatefulWidget {
  const _TribeArmyPicker({required this.tribeId, required this.canEdit, required this.setup});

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
    if (_saving || !widget.canEdit || castle == null || _soldiers.isEmpty) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await const TribeArmyService().save(
        widget.tribeId, TribeArmySetup(castle: castle, soldiers: _soldiers),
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
            SizedBox(width: width, child: _designButton(id, castle: castle)),
        ],
      );
    },
  );

  Widget _designButton(int id, {required bool castle}) {
    final selected = castle ? _castle == id : _soldiers.contains(id);
    final color = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? color.primaryContainer : color.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? color.primary : color.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: !widget.canEdit || _saving ? null : () => setState(() {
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
                aspectRatio: 0.83,
                child: Image.asset('assets/tribes/design-$id.webp',
                  fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true),
              ),
              Padding(
                padding: const EdgeInsets.all(9),
                child: Row(children: [
                  Expanded(child: Text(_designNames[id]!)),
                  if (selected) Icon(Icons.check_circle, size: 17, color: color.primary),
                ]),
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
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              children: [
                Text(widget.canEdit ? 'اختر قلعة واحدة' : 'القلاع',
                  style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                _designs(const [1, 2, 3, 4], castle: true),
                const SizedBox(height: 16),
                Text(widget.canEdit ? 'اختر نوعًا واحدًا أو أكثر للجيش' : 'الجيش',
                  style: Theme.of(context).textTheme.titleMedium),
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
                  if (_failed) const Text('تعذر حفظ التشكيلة. حاول مرة أخرى.'),
                  FilledButton(
                    onPressed: _saving || _castle == null || _soldiers.isEmpty ? null : _save,
                    child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ التشكيلة'),
                  ),
                ],
              ),
            ),
        ]),
      ),
    ),
  );
}
